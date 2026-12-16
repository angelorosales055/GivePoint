import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../core/constants/ph_locations.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/map_tiles.dart';
import '../models/center_model.dart';
import '../services/device_launcher_service.dart';
import '../services/location_service.dart';
import '../services/routing_service.dart';
import 'gradient_button.dart';
import 'status_badge.dart';

class MapFilterOption {
  const MapFilterOption({
    required this.key,
    required this.label,
    required this.predicate,
  });

  final String key;
  final String label;
  final bool Function(CenterModel center) predicate;
}

class LiveCentersMap extends StatefulWidget {
  const LiveCentersMap({
    super.key,
    required this.title,
    required this.subtitle,
    required this.centers,
    required this.isLoading,
    required this.onRefresh,
    required this.filterOptions,
    required this.initialFilterKey,
    required this.primaryActionLabel,
    required this.primaryActionIcon,
    required this.onPrimaryAction,
    this.errorMessage,
    this.isOwnCenter,
    this.headerTrailing,
    this.tileLayerOverride,
    this.locationService,
    this.routingService,
    this.launcherService,
  });

  final String title;
  final String subtitle;
  final List<CenterModel> centers;
  final bool isLoading;
  final String? errorMessage;
  final Future<void> Function() onRefresh;
  final List<MapFilterOption> filterOptions;
  final String initialFilterKey;
  final bool Function(CenterModel center)? isOwnCenter;
  final String Function(CenterModel center) primaryActionLabel;
  final IconData Function(CenterModel center) primaryActionIcon;
  final void Function(CenterModel center) onPrimaryAction;
  final Widget? headerTrailing;
  final Widget? tileLayerOverride;
  final LocationService? locationService;
  final RoutingService? routingService;
  final DeviceLauncherService? launcherService;

  @override
  State<LiveCentersMap> createState() => _LiveCentersMapState();
}

class _LiveCentersMapState extends State<LiveCentersMap> {
  final MapController _mapController = MapController();
  final TextEditingController _searchController = TextEditingController();
  late final LocationService _locationService;
  late final RoutingService _routingService;
  late final DeviceLauncherService _launcher;

  late String _selectedFilterKey;
  String _searchQuery = '';
  CenterModel? _selectedCenter;
  MapLayerStyle? _manualLayerOverride;

  double _currentZoom = 12.8;
  double _currentRotation = 0.0;

  LatLng? _liveLocation;
  String _locationLabel = PhLocations.defaultAreaLabel;
  bool _isTrackingLive = false;
  StreamSubscription<LatLng>? _positionSub;

  NavigationRoute? _activeRoute;
  CenterModel? _routeDestination;
  bool _isLoadingRoute = false;
  int _routeRequestToken = 0;

  @override
  void initState() {
    super.initState();
    _selectedFilterKey = widget.initialFilterKey;
    _locationService = widget.locationService ?? LocationService();
    _routingService = widget.routingService ?? RoutingService();
    _launcher = widget.launcherService ?? DeviceLauncherService();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _detectInitialLocation();
    });
  }

  @override
  void didUpdateWidget(covariant LiveCentersMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedCenter != null) {
      final refreshed = widget.centers
          .where((c) => c.id == _selectedCenter!.id)
          .firstOrNull;
      if (refreshed != null) {
        _selectedCenter = refreshed;
      }
    }
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _detectInitialLocation() async {
    try {
      final detected = await _locationService.detectCurrentLocation();
      if (!mounted) return;
      setState(() {
        _liveLocation = detected.coordinates;
        _locationLabel = detected.label;
      });
    } catch (_) {
      // Keep Davao City center cleanly when GPS is unavailable or denied.
    }
  }

  Future<void> _toggleLiveTracking() async {
    if (_isTrackingLive) {
      await _positionSub?.cancel();
      _positionSub = null;
      if (!mounted) return;
      setState(() => _isTrackingLive = false);
      return;
    }

    try {
      final detected = await _locationService.detectCurrentLocation();
      if (!mounted) return;
      setState(() {
        _liveLocation = detected.coordinates;
        _locationLabel = detected.label;
        _isTrackingLive = true;
      });
      _moveCamera(detected.coordinates, zoom: math.max(_currentZoom, 15.0));

      await _positionSub?.cancel();
      _positionSub = _locationService.watchPositionStream().listen(
        (coords) {
          if (!mounted) return;
          setState(() => _liveLocation = coords);
          if (_isTrackingLive) {
            _moveCamera(coords, zoom: _currentZoom);
          }
        },
        onError: (_) {
          if (mounted) {
            setState(() => _isTrackingLive = false);
          }
        },
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isTrackingLive = false);
      _moveCamera(PhLocations.defaultCenter, zoom: 13.0);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'GPS unavailable. Centered on Davao City — enable location to track live.',
            ),
          ),
        );
    }
  }

  void _moveCamera(LatLng target, {double? zoom}) {
    try {
      _mapController.move(target, zoom ?? _currentZoom);
    } catch (_) {
      // Safe no-op if map controller is not yet attached.
    }
  }

  void _zoomBy(double delta) {
    final nextZoom = (_currentZoom + delta).clamp(10.0, 18.5);
    try {
      _mapController.move(_mapController.camera.center, nextZoom);
      setState(() => _currentZoom = nextZoom);
    } catch (_) {}
  }

  void _resetNorth() {
    try {
      _mapController.rotate(0);
      setState(() => _currentRotation = 0);
    } catch (_) {}
  }

  MapLayerStyle _effectiveLayer(BuildContext context) {
    if (_manualLayerOverride != null) return _manualLayerOverride!;
    return AppColors.isDark(context)
        ? MapLayerStyle.dark
        : MapLayerStyle.street;
  }

  void _cycleMapLayer(BuildContext context) {
    final next = MapTiles.nextStyle(_effectiveLayer(context));
    setState(() => _manualLayerOverride = next);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(MapTiles.labelFor(next))));
  }

  Future<void> _startRouteTo(CenterModel center) async {
    final token = ++_routeRequestToken;
    final origin = _liveLocation ?? PhLocations.defaultCenter;
    setState(() {
      _routeDestination = center;
      _selectedCenter = center;
      _isLoadingRoute = true;
    });

    final route = await _routingService.fetchRoute(
      origin: origin,
      destination: LatLng(center.latitude, center.longitude),
    );
    if (!mounted || token != _routeRequestToken) return;

    setState(() {
      _activeRoute = route;
      _isLoadingRoute = false;
    });

    if (route.points.length >= 2) {
      _fitRouteBounds(route.points);
    } else {
      _moveCamera(LatLng(center.latitude, center.longitude), zoom: 15.0);
    }
  }

  void _clearRoute() {
    _routeRequestToken++;
    setState(() {
      _activeRoute = null;
      _routeDestination = null;
      _isLoadingRoute = false;
    });
  }

  void _fitRouteBounds(List<LatLng> points) {
    try {
      double minLat = points.first.latitude;
      double maxLat = points.first.latitude;
      double minLng = points.first.longitude;
      double maxLng = points.first.longitude;
      for (final p in points) {
        minLat = math.min(minLat, p.latitude);
        maxLat = math.max(maxLat, p.latitude);
        minLng = math.min(minLng, p.longitude);
        maxLng = math.max(maxLng, p.longitude);
      }
      final bounds = LatLngBounds(
        LatLng(minLat, minLng),
        LatLng(maxLat, maxLng),
      );
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.fromLTRB(44, 110, 44, 240),
        ),
      );
    } catch (_) {}
  }

  List<CenterModel> get _filteredCenters {
    final activeOption = widget.filterOptions
            .where((o) => o.key == _selectedFilterKey)
            .firstOrNull ??
        widget.filterOptions.first;
    final q = _searchQuery.trim().toLowerCase();

    return widget.centers.where((center) {
      if (!activeOption.predicate(center)) return false;
      if (q.isEmpty) return true;
      final cats = center.categories.map((c) => c.name.toLowerCase()).join(' ');
      return center.name.toLowerCase().contains(q) ||
          center.organizationName.toLowerCase().contains(q) ||
          center.barangay.toLowerCase().contains(q) ||
          center.city.toLowerCase().contains(q) ||
          center.address.toLowerCase().contains(q) ||
          cats.contains(q);
    }).toList();
  }

  Color _pinColorFor(CenterModel center) {
    final own = widget.isOwnCenter?.call(center);
    if (own == false) {
      return AppColors.primaryTeal;
    }
    switch (center.displayStatus) {
      case 'approved':
        return AppColors.primary;
      case 'pending':
        return AppColors.warning;
      case 'rejected':
        return AppColors.danger;
      case 'inactive':
        return AppColors.textMuted;
      default:
        return AppColors.primary;
    }
  }

  IconData _pinIconFor(CenterModel center) {
    final cats = center.categories.map((c) => c.name.toLowerCase()).join(' ');
    if (cats.contains('medical')) return Icons.local_hospital_rounded;
    if (cats.contains('pet')) return Icons.pets_rounded;
    if (cats.contains('school') || cats.contains('book')) {
      return Icons.school_rounded;
    }
    if (cats.contains('food')) return Icons.volunteer_activism_rounded;
    return Icons.location_on_rounded;
  }

  double _distanceKmTo(CenterModel center) {
    final origin = _liveLocation ?? PhLocations.defaultCenter;
    const dist = Distance();
    return dist.as(
      LengthUnit.Kilometer,
      origin,
      LatLng(center.latitude, center.longitude),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = AppColors.backgroundOf(context);
    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final visibleCenters = _filteredCenters;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          children: [
            // Header + Search + Filter Chips
            Container(
              color: card,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    widget.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w800,
                                      color: heading,
                                    ),
                                  ),
                                ),
                                if (_isTrackingLive) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary
                                          .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.circle,
                                          size: 7,
                                          color: AppColors.primary,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'LIVE',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${widget.subtitle} · $_locationLabel',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: muted),
                            ),
                          ],
                        ),
                      ),
                      if (widget.headerTrailing != null) ...[
                        const SizedBox(width: 8),
                        widget.headerTrailing!,
                      ],
                      IconButton(
                        tooltip: 'Refresh pins',
                        onPressed: widget.isLoading ? null : widget.onRefresh,
                        icon: widget.isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(Icons.refresh_rounded, color: muted),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _searchQuery = value),
                    decoration: InputDecoration(
                      hintText:
                          'Search center, barangay, school, medical, or pet hub',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: widget.filterOptions.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final opt = widget.filterOptions[index];
                        final selected = opt.key == _selectedFilterKey;
                        final count =
                            widget.centers.where(opt.predicate).length;
                        return ChoiceChip(
                          selected: selected,
                          showCheckmark: false,
                          selectedColor: AppColors.mintSurfaceOf(context),
                          backgroundColor: bg,
                          side: BorderSide(
                            color: selected ? AppColors.primary : border,
                          ),
                          label: Text(
                            '${opt.label} ($count)',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: selected ? AppColors.primary : heading,
                            ),
                          ),
                          onSelected: (_) {
                            setState(() {
                              _selectedFilterKey = opt.key;
                              if (_selectedCenter != null &&
                                  !opt.predicate(_selectedCenter!)) {
                                _selectedCenter = null;
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Live Interactive Map
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter:
                          _liveLocation ?? PhLocations.defaultCenter,
                      initialZoom: _currentZoom,
                      minZoom: 10.0,
                      maxZoom: 18.5,
                      onTap: (_, _) {
                        if (_selectedCenter != null) {
                          setState(() => _selectedCenter = null);
                        }
                      },
                      onPositionChanged: (camera, _) {
                        _currentZoom = camera.zoom;
                        _currentRotation = camera.rotation;
                      },
                    ),
                    children: [
                      MapTiles.buildTileLayer(
                        style: _effectiveLayer(context),
                        override: widget.tileLayerOverride,
                      ),
                      if (_activeRoute != null &&
                          _activeRoute!.points.length >= 2)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: _activeRoute!.points,
                              strokeWidth: 8,
                              color: AppColors.primary.withValues(alpha: 0.28),
                            ),
                            Polyline(
                              points: _activeRoute!.points,
                              strokeWidth: 4.5,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      if (_liveLocation != null)
                        CircleLayer(
                          circles: [
                            CircleMarker(
                              point: _liveLocation!,
                              radius: _isTrackingLive ? 34 : 24,
                              color: const Color(0xFF2563EB)
                                  .withValues(alpha: 0.18),
                              borderColor: const Color(0xFF2563EB)
                                  .withValues(alpha: 0.45),
                              borderStrokeWidth: 1.5,
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: [
                          if (_liveLocation != null)
                            Marker(
                              point: _liveLocation!,
                              width: 24,
                              height: 24,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF2563EB),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white,
                                    width: 3,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF2563EB)
                                          .withValues(alpha: 0.45),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ...visibleCenters.map((center) {
                            final isSelected = _selectedCenter?.id == center.id;
                            final pinColor = _pinColorFor(center);
                            return Marker(
                              point: LatLng(center.latitude, center.longitude),
                              width: isSelected ? 52 : 42,
                              height: isSelected ? 52 : 42,
                              child: GestureDetector(
                                onTap: () {
                                  setState(() => _selectedCenter = center);
                                  _moveCamera(
                                    LatLng(center.latitude, center.longitude),
                                    zoom: math.max(_currentZoom, 14.2),
                                  );
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  decoration: BoxDecoration(
                                    color: pinColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: isSelected ? 3.5 : 2.5,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: pinColor.withValues(alpha: 0.45),
                                        blurRadius: isSelected ? 14 : 7,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    _pinIconFor(center),
                                    size: isSelected ? 24 : 19,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ],
                  ),

                  // Top status / error / active route banner
                  Positioned(
                    top: 10,
                    left: 12,
                    right: 68,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.errorMessage != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.dangerSurfaceOf(context),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.danger.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.warning_amber_rounded,
                                  size: 18,
                                  color: AppColors.danger,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    widget.errorMessage!,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.danger,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (_activeRoute != null &&
                            _routeDestination != null)
                          _RouteBanner(
                            destinationName: _routeDestination!.name,
                            route: _activeRoute!,
                            onOpenExternal: () => _launcher.openDirections(
                              latitude: _routeDestination!.latitude,
                              longitude: _routeDestination!.longitude,
                              label: _routeDestination!.name,
                            ),
                            onClose: _clearRoute,
                          )
                        else if (_isLoadingRoute)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: card,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: border),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Calculating road route...',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: heading,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: card.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: border),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.08),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              '${visibleCenters.length} ${visibleCenters.length == 1 ? 'center' : 'centers'} on map · Tap a pin',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: heading,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  // Right-side map control stack
                  Positioned(
                    top: 10,
                    right: 12,
                    child: Column(
                      children: [
                        _MapControlButton(
                          tooltip:
                              'Switch layer (${MapTiles.labelFor(_effectiveLayer(context))})',
                          icon: _effectiveLayer(context) ==
                                  MapLayerStyle.satellite
                              ? Icons.satellite_alt_rounded
                              : (_effectiveLayer(context) == MapLayerStyle.dark
                                  ? Icons.dark_mode_rounded
                                  : Icons.layers_outlined),
                          onPressed: () => _cycleMapLayer(context),
                        ),
                        const SizedBox(height: 8),
                        _MapControlButton(
                          tooltip: _isTrackingLive
                              ? 'Stop live GPS tracking'
                              : 'Track my live location',
                          icon: _isTrackingLive
                              ? Icons.gps_fixed_rounded
                              : Icons.my_location_rounded,
                          highlighted: _isTrackingLive,
                          onPressed: _toggleLiveTracking,
                        ),
                        const SizedBox(height: 8),
                        _MapControlButton(
                          tooltip: 'Zoom in',
                          icon: Icons.add_rounded,
                          onPressed: () => _zoomBy(1.0),
                        ),
                        const SizedBox(height: 6),
                        _MapControlButton(
                          tooltip: 'Zoom out',
                          icon: Icons.remove_rounded,
                          onPressed: () => _zoomBy(-1.0),
                        ),
                        if (_currentRotation.abs() > 1.0) ...[
                          const SizedBox(height: 8),
                          _MapControlButton(
                            tooltip: 'Reset compass north',
                            icon: Icons.explore_outlined,
                            onPressed: _resetNorth,
                          ),
                        ],
                      ],
                    ),
                  ),

                  // Bottom selected center preview card
                  if (_selectedCenter != null)
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 12,
                      child: _SelectedCenterCard(
                        center: _selectedCenter!,
                        distanceKm: _distanceKmTo(_selectedCenter!),
                        isOwnCenter:
                            widget.isOwnCenter?.call(_selectedCenter!),
                        primaryActionLabel:
                            widget.primaryActionLabel(_selectedCenter!),
                        primaryActionIcon:
                            widget.primaryActionIcon(_selectedCenter!),
                        onRoute: () => _startRouteTo(_selectedCenter!),
                        onOpenGoogleMaps: () => _launcher.openDirections(
                          latitude: _selectedCenter!.latitude,
                          longitude: _selectedCenter!.longitude,
                          label: _selectedCenter!.name,
                        ),
                        onPrimaryAction: () =>
                            widget.onPrimaryAction(_selectedCenter!),
                        onClose: () => setState(() => _selectedCenter = null),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.highlighted = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: highlighted ? AppColors.primary : card,
        elevation: 3,
        shadowColor: Colors.black.withValues(alpha: 0.22),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: highlighted ? AppColors.primary : border,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onPressed,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(
              icon,
              size: 20,
              color: highlighted ? Colors.white : AppColors.headingOf(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _RouteBanner extends StatelessWidget {
  const _RouteBanner({
    required this.destinationName,
    required this.route,
    required this.onOpenExternal,
    required this.onClose,
  });

  final String destinationName;
  final NavigationRoute route;
  final VoidCallback onOpenExternal;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final nextStep = route.steps.isNotEmpty
        ? route.steps.first.instruction
        : 'Head toward destination';
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.directions_rounded, color: Colors.white, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${route.durationMinutes} min · ${route.distanceKm.toStringAsFixed(1)} km to $destinationName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  nextStep,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onOpenExternal,
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(0, 32),
            ),
            child: const Text(
              'Maps',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
          IconButton(
            tooltip: 'Clear route',
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, color: Colors.white, size: 18),
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _SelectedCenterCard extends StatelessWidget {
  const _SelectedCenterCard({
    required this.center,
    required this.distanceKm,
    required this.isOwnCenter,
    required this.primaryActionLabel,
    required this.primaryActionIcon,
    required this.onRoute,
    required this.onOpenGoogleMaps,
    required this.onPrimaryAction,
    required this.onClose,
  });

  final CenterModel center;
  final double distanceKm;
  final bool? isOwnCenter;
  final String primaryActionLabel;
  final IconData primaryActionIcon;
  final VoidCallback onRoute;
  final VoidCallback onOpenGoogleMaps;
  final VoidCallback onPrimaryAction;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusBadge.fromStatus(center.displayStatus),
              if (isOwnCenter == true) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.mintSurfaceOf(context),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Your center',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              Text(
                '${distanceKm.toStringAsFixed(1)} km',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: muted,
                ),
              ),
              const SizedBox(width: 4),
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: onClose,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Icon(Icons.close_rounded, size: 18, color: muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            center.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: heading,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${center.organizationName} · ${center.barangay}, ${center.city}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, color: muted),
          ),
          const SizedBox(height: 6),
          Text(
            '${center.formattedHours} · ${center.categories.map((c) => c.name).take(3).join(', ')}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: muted),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: onRoute,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                icon: const Icon(Icons.alt_route_rounded, size: 17),
                label: const Text('Route'),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: onOpenGoogleMaps,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(42, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: const Icon(Icons.directions_rounded, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: GradientButton(
                  label: primaryActionLabel,
                  icon: primaryActionIcon,
                  height: 42,
                  onPressed: onPrimaryAction,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
