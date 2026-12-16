import 'package:latlong2/latlong.dart';
import '../../models/center_model.dart';

class MapCenterCluster {
  const MapCenterCluster({
    required this.position,
    required this.centers,
  });

  final LatLng position;
  final List<CenterModel> centers;

  bool get isSingle => centers.length == 1;
}

class MarkerClusterer {
  MarkerClusterer._();

  static List<MapCenterCluster> cluster(
    List<CenterModel> centers, {
    required double zoom,
  }) {
    if (zoom >= 13.5 || centers.length <= 1) {
      return centers
          .map(
            (c) => MapCenterCluster(
              position: LatLng(c.latitude, c.longitude),
              centers: [c],
            ),
          )
          .toList();
    }

    final thresholdDeg = zoom < 11.5 ? 0.025 : 0.01;
    final used = <int>{};
    final clusters = <MapCenterCluster>[];

    for (var i = 0; i < centers.length; i++) {
      if (used.contains(i)) continue;
      used.add(i);
      final base = centers[i];
      final group = <CenterModel>[base];

      for (var j = i + 1; j < centers.length; j++) {
        if (used.contains(j)) continue;
        final candidate = centers[j];
        final dLat = (base.latitude - candidate.latitude).abs();
        final dLng = (base.longitude - candidate.longitude).abs();
        if (dLat <= thresholdDeg && dLng <= thresholdDeg) {
          used.add(j);
          group.add(candidate);
        }
      }

      final avgLat =
          group.map((c) => c.latitude).reduce((a, b) => a + b) / group.length;
      final avgLng =
          group.map((c) => c.longitude).reduce((a, b) => a + b) / group.length;

      clusters.add(
        MapCenterCluster(
          position: LatLng(avgLat, avgLng),
          centers: group,
        ),
      );
    }

    return clusters;
  }
}
