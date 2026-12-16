import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart';

class RouteStep {
  const RouteStep({
    required this.instruction,
    required this.distanceMeters,
  });

  final String instruction;
  final double distanceMeters;
}

class NavigationRoute {
  const NavigationRoute({
    required this.points,
    required this.distanceKm,
    required this.durationMinutes,
    required this.steps,
    this.isFallback = false,
  });

  final List<LatLng> points;
  final double distanceKm;
  final int durationMinutes;
  final List<RouteStep> steps;
  final bool isFallback;
}

class RoutingService {
  RoutingService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 8),
                receiveTimeout: const Duration(seconds: 10),
              ),
            );

  final Dio _dio;

  Future<NavigationRoute> fetchRoute({
    required LatLng origin,
    required LatLng destination,
    String profile = 'driving',
  }) async {
    try {
      final url =
          'https://router.project-osrm.org/route/v1/$profile/'
          '${origin.longitude},${origin.latitude};'
          '${destination.longitude},${destination.latitude}';
      final response = await _dio.get<Map<String, dynamic>>(
        url,
        queryParameters: const {
          'overview': 'full',
          'geometries': 'geojson',
          'steps': 'true',
        },
      );

      final routes = response.data?['routes'] as List<dynamic>? ?? const [];
      if (routes.isNotEmpty) {
        final route = routes.first as Map<String, dynamic>;
        final geometry = route['geometry'] as Map<String, dynamic>? ?? const {};
        final coords = geometry['coordinates'] as List<dynamic>? ?? const [];
        final points = coords
            .whereType<List<dynamic>>()
            .where((pair) => pair.length >= 2)
            .map(
              (pair) => LatLng(
                (pair[1] as num).toDouble(),
                (pair[0] as num).toDouble(),
              ),
            )
            .toList();

        final distanceMeters = (route['distance'] as num?)?.toDouble() ?? 0;
        final durationSecs = (route['duration'] as num?)?.toDouble() ?? 0;

        final steps = <RouteStep>[];
        final legs = route['legs'] as List<dynamic>? ?? const [];
        if (legs.isNotEmpty) {
          final rawSteps =
              (legs.first as Map<String, dynamic>)['steps'] as List<dynamic>? ??
                  const [];
          for (final s in rawSteps.whereType<Map<String, dynamic>>()) {
            final maneuver =
                s['maneuver'] as Map<String, dynamic>? ?? const {};
            final type = (maneuver['type'] as String? ?? 'continue').trim();
            final modifier = (maneuver['modifier'] as String? ?? '').trim();
            final street = (s['name'] as String? ?? '').trim();
            final instruction = _buildInstruction(type, modifier, street);
            steps.add(
              RouteStep(
                instruction: instruction,
                distanceMeters: (s['distance'] as num?)?.toDouble() ?? 0,
              ),
            );
          }
        }

        if (points.length >= 2) {
          return NavigationRoute(
            points: points,
            distanceKm: (distanceMeters / 1000.0),
            durationMinutes: (durationSecs / 60.0).ceil().clamp(1, 999),
            steps: steps,
          );
        }
      }
    } catch (_) {
      // Fall back gracefully to direct route line if OSRM is unreachable.
    }

    const distanceCalc = Distance();
    final meters = distanceCalc.as(LengthUnit.Meter, origin, destination);
    final km = meters / 1000.0;
    final mins = ((km / 25.0) * 60.0).ceil().clamp(1, 999);
    return NavigationRoute(
      points: [origin, destination],
      distanceKm: km,
      durationMinutes: mins,
      steps: const [
        RouteStep(
          instruction: 'Head toward the donation center pin',
          distanceMeters: 0,
        ),
      ],
      isFallback: true,
    );
  }

  String _buildInstruction(String type, String modifier, String street) {
    final onStreet = street.isNotEmpty ? ' onto $street' : '';
    switch (type) {
      case 'depart':
        return street.isNotEmpty ? 'Head out on $street' : 'Start route';
      case 'arrive':
        return 'Arrive at donation center';
      case 'turn':
        return 'Turn ${modifier.isNotEmpty ? modifier : 'ahead'}$onStreet';
      case 'roundabout':
      case 'rotary':
        return 'Enter roundabout$onStreet';
      case 'merge':
        return 'Merge ${modifier.isNotEmpty ? modifier : ''}$onStreet'.trim();
      default:
        return street.isNotEmpty
            ? 'Continue on $street'
            : 'Continue straight';
    }
  }
}
