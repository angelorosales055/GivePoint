import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../core/constants/app_messages.dart';
import '../core/constants/ph_locations.dart';

class LocationUnavailableException implements Exception {
  LocationUnavailableException([this.message = AppMessages.locationUnavailable]);
  final String message;

  @override
  String toString() => message;
}

class DetectedLocation {
  const DetectedLocation({
    required this.coordinates,
    required this.label,
    required this.fromGps,
  });

  final LatLng coordinates;
  final String label;
  final bool fromGps;
}

class LocationService {
  LocationService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 6),
                receiveTimeout: const Duration(seconds: 8),
                headers: {
                  if (!kIsWeb)
                    'User-Agent': 'GivePointApp/1.0 (davao-donation-locator)',
                  'Accept': 'application/json',
                },
              ),
            );

  final Dio _dio;
  Geocoding? _geocoder;
  Geocoding get _geocoding => _geocoder ??= Geocoding();

  Future<DetectedLocation> detectCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw LocationUnavailableException();
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw LocationUnavailableException();
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );

      final coords = LatLng(position.latitude, position.longitude);
      final label = await _reverseLabel(coords);
      return DetectedLocation(
        coordinates: coords,
        label: label,
        fromGps: true,
      );
    } on LocationUnavailableException {
      rethrow;
    } catch (_) {
      throw LocationUnavailableException();
    }
  }

  Stream<LatLng> watchPositionStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).map((pos) => LatLng(pos.latitude, pos.longitude));
  }

  Future<String> _reverseLabel(LatLng coords) async {
    try {
      final placemarks = await _geocoding.placemarkFromCoordinates(
        coords.latitude,
        coords.longitude,
      );
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        final parts = [
          if ((place.subLocality ?? '').isNotEmpty) place.subLocality!,
          if ((place.locality ?? '').isNotEmpty) place.locality!,
        ];
        if (parts.isNotEmpty) {
          return parts.join(', ');
        }
      }
    } catch (_) {
      // Reverse geocoding is optional; fall back cleanly.
    }
    return PhLocations.defaultAreaLabel;
  }

  /// Geocodes a structured street address, barangay, and city into real
  /// coordinates using free OpenStreetMap Nominatim (works on Web & Mobile),
  /// falling back to Davao City barangay presets if offline.
  Future<LatLng?> geocodeAddress({
    required String address,
    required String barangay,
    required String city,
  }) async {
    final cleanAddr = address.trim();
    final cleanBrgy = barangay.trim();
    final cleanCity =
        city.trim().isNotEmpty ? city.trim() : PhLocations.defaultAreaLabel;
    final isDavao = cleanCity.toLowerCase().contains('davao');

    // Normalize common Davao spelling variants ("Maa" -> "Ma-a") for Nominatim.
    final normalizedBrgy =
        cleanBrgy.toLowerCase() == 'maa' ? 'Ma-a' : cleanBrgy;

    final queries = <String>[
      if (cleanAddr.isNotEmpty && normalizedBrgy.isNotEmpty)
        '$cleanAddr, $normalizedBrgy, $cleanCity, Philippines',
      if (cleanAddr.isNotEmpty) '$cleanAddr, $cleanCity, Philippines',
      if (normalizedBrgy.isNotEmpty) '$normalizedBrgy, $cleanCity, Philippines',
    ];

    for (final q in queries) {
      final hit = await _nominatimSearch(q, biasDavao: isDavao);
      if (hit != null) return hit;
    }

    // Offline / fallback: match Davao City barangay presets cleanly.
    final preset = PhLocations.matchPreset(
          '$cleanBrgy, $cleanCity',
          allowGenericCityFallback: false,
        ) ??
        PhLocations.matchPreset(
          '$cleanAddr $cleanBrgy',
          allowGenericCityFallback: false,
        );
    return preset?.coordinates;
  }

  Future<LatLng?> _nominatimSearch(
    String query, {
    bool biasDavao = true,
  }) async {
    try {
      final params = <String, dynamic>{
        'format': 'json',
        'limit': 1,
        'countrycodes': 'ph',
        'q': query,
      };
      if (biasDavao) {
        // Davao City metro bounding box (left, top, right, bottom)
        params['viewbox'] = '125.25,7.38,125.72,6.92';
        params['bounded'] = 1;
      }
      final resp = await _dio.get<List<dynamic>>(
        'https://nominatim.openstreetmap.org/search',
        queryParameters: params,
      );
      final list = resp.data;
      if (list != null && list.isNotEmpty) {
        final first = list.first as Map<String, dynamic>;
        final lat = double.tryParse('${first['lat']}');
        final lon = double.tryParse('${first['lon']}');
        if (lat != null && lon != null) {
          return LatLng(lat, lon);
        }
      }
    } catch (_) {
      // Network or rate-limit failure; fall back cleanly.
    }
    return null;
  }

  Future<DetectedLocation> resolveArea(String input) async {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      throw LocationUnavailableException();
    }

    final specificPreset = PhLocations.matchPreset(
      trimmed,
      allowGenericCityFallback: false,
    );
    if (specificPreset != null) {
      return DetectedLocation(
        coordinates: specificPreset.coordinates,
        label: specificPreset.label,
        fromGps: false,
      );
    }

    // Try Nominatim forward geocoding (works on both Web and Mobile).
    final lower = trimmed.toLowerCase();
    final isJustDavao =
        lower == 'davao' || lower == 'davao city' || lower == 'dvo';
    if (!isJustDavao) {
      final query = lower.contains('philippines')
          ? trimmed
          : (lower.contains('city')
              ? '$trimmed, Philippines'
              : '$trimmed, Davao City, Philippines');
      final nominatimCoords = await _nominatimSearch(
        query,
        biasDavao: !lower.contains('manila') && !lower.contains('quezon'),
      );
      if (nominatimCoords != null) {
        return DetectedLocation(
          coordinates: nominatimCoords,
          label: trimmed,
          fromGps: false,
        );
      }

      try {
        final locations = await _geocoding.locationFromAddress(query);
        if (locations.isNotEmpty) {
          final loc = locations.first;
          return DetectedLocation(
            coordinates: LatLng(loc.latitude, loc.longitude),
            label: trimmed,
            fromGps: false,
          );
        }
      } catch (_) {
        // Fall through to generic preset / default Davao City center.
      }
    }

    final fallbackPreset = PhLocations.matchPreset(trimmed);
    return DetectedLocation(
      coordinates: fallbackPreset?.coordinates ?? PhLocations.defaultCenter,
      label: fallbackPreset?.label ?? trimmed,
      fromGps: false,
    );
  }
}
