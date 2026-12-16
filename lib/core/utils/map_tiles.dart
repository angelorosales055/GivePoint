import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

enum MapLayerStyle { street, satellite, dark }

class MapTiles {
  MapTiles._();

  /// Sleek desaturated dark-emerald charcoal color matrix applied to free
  /// OpenStreetMap tiles so Dark Mode maps require ZERO third-party API keys
  /// and avoid magenta/purple park artifacts.
  static const ColorFilter _darkModeTileFilter = ColorFilter.matrix(<double>[
    -0.36, -0.44, -0.08, 0, 224,
    -0.24, -0.52, -0.10, 0, 232,
    -0.28, -0.50, -0.06, 0, 232,
    0, 0, 0, 1, 0,
  ]);

  static Widget buildTileLayer({
    required MapLayerStyle style,
    Widget? override,
  }) {
    if (override != null) return override;
    switch (style) {
      case MapLayerStyle.satellite:
        return TileLayer(
          urlTemplate:
              'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
          userAgentPackageName: 'com.givepoint.app',
          maxNativeZoom: 18,
          maxZoom: 19,
        );
      case MapLayerStyle.dark:
        return TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.givepoint.app',
          maxNativeZoom: 19,
          maxZoom: 19,
          tileBuilder: (context, tileWidget, tile) {
            return ColorFiltered(
              colorFilter: _darkModeTileFilter,
              child: tileWidget,
            );
          },
        );
      case MapLayerStyle.street:
        return TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.givepoint.app',
          maxNativeZoom: 19,
          maxZoom: 19,
        );
    }
  }

  static String labelFor(MapLayerStyle style) {
    switch (style) {
      case MapLayerStyle.street:
        return 'Street map view';
      case MapLayerStyle.satellite:
        return 'Satellite imagery view';
      case MapLayerStyle.dark:
        return 'Dark map view';
    }
  }

  static MapLayerStyle nextStyle(MapLayerStyle current) {
    switch (current) {
      case MapLayerStyle.street:
        return MapLayerStyle.satellite;
      case MapLayerStyle.satellite:
        return MapLayerStyle.dark;
      case MapLayerStyle.dark:
        return MapLayerStyle.street;
    }
  }
}
