import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_messages.dart';
import '../../core/constants/ph_locations.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/map_tiles.dart';
import '../../core/utils/marker_clusterer.dart';
import '../../models/center_model.dart';
import '../../models/item_category.dart';
import '../../providers/auth_provider.dart';
import '../../providers/centers_provider.dart';
import '../../providers/saved_centers_provider.dart';
import '../../services/device_launcher_service.dart';
import '../../widgets/center_card.dart';
import '../../widgets/emergency_relief_banner.dart';
import '../../widgets/error_retry_view.dart';
import '../../widgets/filter_chip_bar.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/shimmer_skeleton.dart';
import '../../widgets/sponsor_ad_banner.dart';
import 'center_details_screen.dart';
import 'filter_screen.dart';
import 'manual_location_screen.dart';

class DonorMapScreen extends StatefulWidget {
  const DonorMapScreen({
    super.key,
    this.onOpenFilter,
    this.onOpenCenterDetails,
    this.onToggleSave,
    this.tileLayerOverride,
  });

  final VoidCallback? onOpenFilter;
  final void Function(CenterModel center)? onOpenCenterDetails;
  final void Function(CenterModel center)? onToggleSave;
  final Widget? tileLayerOverride;

  @override
  State<DonorMapScreen> createState() => _DonorMapScreenState();
}

class _DonorMapScreenState extends State<DonorMapScreen> {
  final MapController _mapController = MapController();
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _showSearchDropdown = false;
  final DeviceLauncherService _launcher = DeviceLauncherService();
  Timer? _searchDebounce;
  double _currentZoom = 13.5;
  double _currentRotation = 0.0;
  double _sheetExtent = 0.52;
  MapLayerStyle? _manualLayerOverride;
  bool _onlyOpenNow = false;
  bool _onlyUrgentNeeds = false;
  bool _onlyVerifiedPartners = false;

  bool get _hasQuickToggles =>
      _onlyOpenNow || _onlyUrgentNeeds || _onlyVerifiedPartners;

  List<CenterModel> _applyQuickFilters(List<CenterModel> raw) {
    if (!_hasQuickToggles) return raw;
    return raw.where((c) {
      if (_onlyOpenNow && !c.isOpenNow) return false;
      if (_onlyUrgentNeeds &&
          !c.categories.any((cat) => cat.isUrgent) &&
          (c.needsNote == null || c.needsNote!.trim().isEmpty)) {
        return false;
      }
      if (_onlyVerifiedPartners && !c.isVerifiedPartner) return false;
      return true;
    }).toList();
  }

  static const double _sheetMin = 0.16;
  static const double _sheetMid = 0.52;
  static const double _sheetMax = 0.88;

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(() {
      if (mounted) {
        setState(() {
          _showSearchDropdown = _searchFocusNode.hasFocus &&
              _searchController.text.trim().isNotEmpty;
        });
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CentersProvider>().initializeLocationAndLoad();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchFocusNode.dispose();
    _searchController.dispose();
    _sheetController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  void _animateSheetTo(double target) {
    if (!_sheetController.isAttached) return;
    _sheetController.animateTo(
      target.clamp(_sheetMin, _sheetMax),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutCubic,
    );
  }

  void _toggleSheetExpand() {
    final current =
        _sheetController.isAttached ? _sheetController.size : _sheetExtent;
    if (current < 0.25) {
      _animateSheetTo(_sheetMid);
    } else if (current < 0.72) {
      _animateSheetTo(_sheetMax);
    } else {
      _animateSheetTo(_sheetMin);
    }
  }

  void _snapSheetAfterDrag(double velocityY) {
    if (!_sheetController.isAttached) return;
    final current = _sheetController.size;
    // Dragging down has positive velocityY; dragging up has negative velocityY.
    if (velocityY > 350) {
      _animateSheetTo(current > _sheetMid ? _sheetMid : _sheetMin);
      return;
    }
    if (velocityY < -350) {
      _animateSheetTo(current < _sheetMid ? _sheetMid : _sheetMax);
      return;
    }
    const stops = [_sheetMin, _sheetMid, _sheetMax];
    var nearest = stops.first;
    var bestDist = (current - nearest).abs();
    for (final s in stops) {
      final d = (current - s).abs();
      if (d < bestDist) {
        bestDist = d;
        nearest = s;
      }
    }
    _animateSheetTo(nearest);
  }

  MapLayerStyle _effectiveLayer(BuildContext context) {
    if (_manualLayerOverride != null) return _manualLayerOverride!;
    return AppColors.isDark(context)
        ? MapLayerStyle.dark
        : MapLayerStyle.street;
  }

  void _cycleMapLayer(BuildContext context) {
    HapticFeedback.lightImpact();
    final next = MapTiles.nextStyle(_effectiveLayer(context));
    setState(() => _manualLayerOverride = next);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(MapTiles.labelFor(next))));
  }

  Widget _buildTileLayer(BuildContext context) {
    return MapTiles.buildTileLayer(
      style: _effectiveLayer(context),
      override: widget.tileLayerOverride,
    );
  }

  List<ItemCategory> _safeCategories(BuildContext context) {
    try {
      return context.watch<AuthProvider>().categories;
    } on ProviderNotFoundException {
      return const [];
    }
  }

  SavedCentersProvider? _safeSavedProvider(BuildContext context) {
    try {
      return context.read<SavedCentersProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _handleToggleSave(
    CenterModel center,
    CentersProvider provider,
  ) async {
    HapticFeedback.lightImpact();
    if (widget.onToggleSave != null) {
      widget.onToggleSave!(center);
      return;
    }
    final savedProvider = _safeSavedProvider(context);
    if (savedProvider == null) return;
    final res = await savedProvider.toggleSave(center);
    provider.updateSavedFlag(center.id, res.isSaved);
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(res.message)));
    }
  }

  Future<void> _startRoute(
    CentersProvider provider,
    CenterModel center,
  ) async {
    await provider.startRouteTo(center);
    if (!mounted) return;
    final route = provider.activeRoute;
    if (route != null && route.points.length >= 2) {
      _fitRouteBounds(route.points);
    } else {
      _focusMapOn(LatLng(center.latitude, center.longitude), zoom: 15.0);
    }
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
          padding: const EdgeInsets.fromLTRB(44, 110, 44, 230),
        ),
      );
    } catch (_) {
      // Safe no-op if map controller is not yet attached.
    }
  }

  void _openManualLocation() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ManualLocationScreen(
          showBackButton: true,
          tileLayerOverride: widget.tileLayerOverride,
          onResolved: () {
            if (mounted) {
              _focusMapOn(context.read<CentersProvider>().currentLocation);
            }
          },
        ),
      ),
    );
  }

  void _submitSearch(CentersProvider provider, String rawValue) {
    _searchDebounce?.cancel();
    _searchFocusNode.unfocus();
    setState(() => _showSearchDropdown = false);
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty) {
      if (provider.searchQuery.isNotEmpty) {
        provider.setSearchQuery('');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter a center name or area to search.'),
          ),
        );
      }
      return;
    }
    provider.setSearchQuery(trimmed);
  }

  void _onSearchChanged(CentersProvider provider, String value) {
    final trimmed = value.trim();
    setState(() {
      _showSearchDropdown = trimmed.isNotEmpty;
    });
    _searchDebounce?.cancel();
    if (trimmed.isEmpty) {
      if (provider.searchQuery.isNotEmpty) {
        provider.setSearchQuery('');
      }
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        provider.setSearchQuery(trimmed);
      }
    });
  }

  List<PhLocationPreset> _matchingPlaces(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return PhLocations.presets
        .where((p) => p.label.toLowerCase().contains(q))
        .take(4)
        .toList();
  }

  List<CenterModel> _matchingCenters(CentersProvider provider, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return provider.centers
        .where(
          (c) =>
              c.name.toLowerCase().contains(q) ||
              c.barangay.toLowerCase().contains(q) ||
              c.organizationName.toLowerCase().contains(q),
        )
        .take(4)
        .toList();
  }

  void _openFilters() {
    if (widget.onOpenFilter != null) {
      widget.onOpenFilter!();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const FilterCentersScreen(),
      ),
    );
  }

  void _openCenter(CenterModel center) {
    if (widget.onOpenCenterDetails != null) {
      widget.onOpenCenterDetails!(center);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CenterDetailsScreen(
          initialCenter: center,
          tileLayerOverride: widget.tileLayerOverride,
          onNavigateOnMap: (dest) {
            final provider = context.read<CentersProvider>();
            _startRoute(provider, dest);
          },
          onToggleSave: widget.onToggleSave != null
              ? (c) async => widget.onToggleSave!(c)
              : null,
        ),
      ),
    );
  }

  void _focusMapOn(LatLng target, {double zoom = 15.0}) {
    try {
      _mapController.move(target, zoom);
    } catch (_) {
      // Safe no-op if map controller is not yet attached (e.g. unit test).
    }
  }

  void _zoomBy(double delta) {
    final next = (_currentZoom + delta).clamp(10.0, 19.0);
    setState(() => _currentZoom = next);
    try {
      _mapController.move(_mapController.camera.center, next);
    } catch (_) {
      // Safe no-op in tests.
    }
  }

  void _resetNorth() {
    try {
      _mapController.rotate(0.0);
      setState(() => _currentRotation = 0.0);
    } catch (_) {
      // Safe no-op in tests.
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CentersProvider>();
    final bg = AppColors.backgroundOf(context);
    final card = AppColors.cardOf(context);

    if (provider.locationUnavailable && provider.centers.isEmpty) {
      return ManualLocationScreen(
        showBackButton: false,
        tileLayerOverride: widget.tileLayerOverride,
      );
    }

    final visibleCenters = _applyQuickFilters(provider.centers);
    final clusters = MarkerClusterer.cluster(
      visibleCenters,
      zoom: _currentZoom,
    );
    final activeRoute = provider.activeRoute;
    final routeDest = provider.routeDestination;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(context, provider),
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: provider.currentLocation,
                      initialZoom: _currentZoom,
                      minZoom: 5.0,
                      maxZoom: 19.0,
                      onPositionChanged: (camera, _) {
                        final zoomChanged =
                            (camera.zoom - _currentZoom).abs() >= 0.35;
                        final rotChanged =
                            (camera.rotation - _currentRotation).abs() >= 2.0;
                        if (zoomChanged || rotChanged) {
                          setState(() {
                            _currentZoom = camera.zoom;
                            _currentRotation = camera.rotation;
                          });
                        }
                      },
                      onTap: (_, _) {
                        if (_showSearchDropdown) {
                          _searchFocusNode.unfocus();
                          setState(() => _showSearchDropdown = false);
                        }
                        provider.selectCenter(null);
                      },
                    ),
                    children: [
                      _buildTileLayer(context),
                      if (activeRoute != null &&
                          activeRoute.points.length >= 2)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: activeRoute.points,
                              strokeWidth: 9.0,
                              color: const Color(0xFF0E7A6D)
                                  .withValues(alpha: 0.35),
                            ),
                            Polyline(
                              points: activeRoute.points,
                              strokeWidth: 5.0,
                              color: const Color(0xFF1A73E8),
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: [
                          // Google-Maps-style pulsing live user location dot + halo
                          Marker(
                            point: provider.currentLocation,
                            width: 66,
                            height: 66,
                            child: _LiveUserLocationDot(
                              isLive: provider.isLiveTracking,
                            ),
                          ),
                          ...clusters.map((cluster) {
                            if (!cluster.isSingle) {
                              return Marker(
                                point: cluster.position,
                                width: 46,
                                height: 46,
                                child: GestureDetector(
                                  onTap: () => _focusMapOn(
                                    cluster.position,
                                    zoom: (_currentZoom + 2).clamp(14.0, 18.0),
                                  ),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      gradient: AppColors.primaryGradient,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2.5,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black26,
                                          blurRadius: 8,
                                        ),
                                      ],
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '${cluster.centers.length}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }

                            final center = cluster.centers.first;
                            final isSelected =
                                provider.selectedCenter?.id == center.id ||
                                    routeDest?.id == center.id;
                            return Marker(
                              point: cluster.position,
                              width: isSelected ? 128 : 44,
                              height: isSelected ? 46 : 44,
                              child: GestureDetector(
                                onTap: () {
                                  provider.selectCenter(center);
                                  _focusMapOn(cluster.position);
                                  _openCenter(center);
                                },
                                child: isSelected
                                    ? _SelectedMarkerPill(center: center)
                                    : _CenterPinMarker(center: center),
                              ),
                            );
                          }),
                        ],
                      ),
                    ],
                  ),
                  if (routeDest != null)
                    Positioned(
                      left: 12,
                      right: 68,
                      top: 12,
                      child: _ActiveRouteBanner(
                        destination: routeDest,
                        route: activeRoute,
                        isLoading: provider.isLoadingRoute,
                        onOpenExternal: () => _launcher.openDirections(
                          latitude: routeDest.latitude,
                          longitude: routeDest.longitude,
                          label: routeDest.name,
                        ),
                        onClose: () => provider.clearRoute(),
                      ),
                    )
                  else
                    Positioned(
                      left: 12,
                      right: 68,
                      top: 12,
                      child: EmergencyReliefBanner(
                        onTapAlert: (alert) async {
                          HapticFeedback.lightImpact();
                          final brgy = (alert.barangay ?? '').trim();
                          final isSpecificBarangay = brgy.isNotEmpty &&
                              brgy.toLowerCase() != 'davao city' &&
                              brgy.toLowerCase() != 'all davao city';
                          if (isSpecificBarangay) {
                            await provider.setManualArea(brgy);
                            if (mounted) {
                              _focusMapOn(provider.currentLocation, zoom: 14.0);
                            }
                          } else {
                            await showDialog<void>(
                              context: context,
                              builder: (dlgCtx) => AlertDialog(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                title: Row(
                                  children: [
                                    const Icon(
                                      Icons.campaign_rounded,
                                      color: AppColors.danger,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        alert.title,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                content: Text(
                                  alert.message,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    height: 1.45,
                                  ),
                                ),
                                actions: [
                                  FilledButton(
                                    onPressed: () =>
                                        Navigator.of(dlgCtx).pop(),
                                    child: const Text('Got it'),
                                  ),
                                ],
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  // Google-Maps-style floating right control buttons
                  Positioned(
                    right: 12,
                    top: 12,
                    child: Column(
                      children: [
                        _MapControlFab(
                          icon: _effectiveLayer(context) ==
                                  MapLayerStyle.satellite
                              ? Icons.satellite_alt_rounded
                              : Icons.layers_rounded,
                          tooltip: 'Switch map layer (Street / Satellite / Dark)',
                          onTap: () => _cycleMapLayer(context),
                        ),
                        const SizedBox(height: 8),
                        _MapControlFab(
                          icon: Icons.explore_rounded,
                          tooltip: 'Reset compass north',
                          iconColor: _currentRotation.abs() > 2
                              ? AppColors.danger
                              : AppColors.primary,
                          onTap: _resetNorth,
                        ),
                        const SizedBox(height: 8),
                        _MapControlFab(
                          icon: Icons.add_rounded,
                          tooltip: 'Zoom in',
                          onTap: () => _zoomBy(1.2),
                        ),
                        const SizedBox(height: 6),
                        _MapControlFab(
                          icon: Icons.remove_rounded,
                          tooltip: 'Zoom out',
                          onTap: () => _zoomBy(-1.2),
                        ),
                        const SizedBox(height: 8),
                        _MapControlFab(
                          icon: provider.isLiveTracking
                              ? Icons.gps_fixed_rounded
                              : Icons.my_location_rounded,
                          tooltip: provider.isLiveTracking
                              ? 'Live GPS tracking active (tap to stop)'
                              : 'Track my live location',
                          highlighted: provider.isLiveTracking,
                          onTap: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            final ok = await provider.toggleLiveTracking(
                              onPositionUpdate: (pos) {
                                if (mounted) _focusMapOn(pos, zoom: _currentZoom);
                              },
                            );
                            if (!mounted) return;
                            if (ok) {
                              _focusMapOn(provider.currentLocation, zoom: 16.0);
                              messenger
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  const SnackBar(
                                    content: Text('Live GPS tracking enabled.'),
                                  ),
                                );
                            } else if (!provider.isLiveTracking &&
                                provider.locationUnavailable) {
                              _openManualLocation();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final sheetMaxHeight = constraints.maxHeight;
                      return NotificationListener<
                          DraggableScrollableNotification>(
                        onNotification: (notification) {
                          if ((notification.extent - _sheetExtent).abs() >
                              0.04) {
                            setState(() => _sheetExtent = notification.extent);
                          }
                          return false;
                        },
                        child: DraggableScrollableSheet(
                          controller: _sheetController,
                          initialChildSize:
                              routeDest != null ? 0.26 : _sheetMid,
                          minChildSize: _sheetMin,
                          maxChildSize: _sheetMax,
                          snap: true,
                          snapSizes: const [_sheetMin, _sheetMid, _sheetMax],
                          builder: (context, scrollController) {
                            return Container(
                              decoration: BoxDecoration(
                                color: card,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(24),
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 14,
                                    offset: Offset(0, -2),
                                  ),
                                ],
                              ),
                              child: _buildSheetBody(
                                context,
                                provider,
                                scrollController,
                                sheetMaxHeight,
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
                  if (_showSearchDropdown)
                    Positioned(
                      top: 6,
                      left: 16,
                      right: 16,
                      child: _buildSearchSuggestionsOverlay(context, provider),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, CentersProvider provider) {
    final activeCategoryCount = provider.selectedCategoryIds.length;
    final card = AppColors.cardOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    return Container(
      color: card,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: _openManualLocation,
                  borderRadius: BorderRadius.circular(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'GIVE NEAR YOU',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              provider.areaLabel,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: heading,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: heading,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (provider.isLiveTracking)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1A73E8).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 8, color: Color(0xFF1A73E8)),
                      SizedBox(width: 5),
                      Text(
                        'LIVE',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1A73E8),
                        ),
                      ),
                    ],
                  ),
                ),
              IconButton(
                onPressed: _openManualLocation,
                tooltip: 'Change city or barangay',
                icon: const Icon(
                  Icons.location_on_outlined,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (value) => _submitSearch(provider, value),
                  onChanged: (value) => _onSearchChanged(provider, value),
                  decoration: InputDecoration(
                    hintText: 'Search barangay, school, medical, or pet center',
                    prefixIcon: IconButton(
                      tooltip: 'Search centers',
                      onPressed: () =>
                          _submitSearch(provider, _searchController.text),
                      icon: Icon(Icons.search_rounded, color: muted),
                    ),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchDebounce?.cancel();
                              _searchController.clear();
                              _searchFocusNode.unfocus();
                              provider.setSearchQuery('');
                              setState(() => _showSearchDropdown = false);
                            },
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Badge(
                isLabelVisible: activeCategoryCount > 0,
                label: Text('$activeCategoryCount'),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: _openFilters,
                      child: const SizedBox(
                        width: 48,
                        height: 48,
                        child: Icon(Icons.tune_rounded, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          _buildQuickFilterPills(context, provider),
          FilterChipBar(
            categories: _safeCategories(context),
            selectedIds: provider.selectedCategoryIds,
            radiusKm: provider.radiusKm,
            onToggle: (cat) {
              final next = List<int>.from(provider.selectedCategoryIds)
                ..remove(cat.id);
              provider.applyFilters(
                categoryIds: next,
                radiusKm: provider.radiusKm,
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildQuickFilterPills(
    BuildContext context,
    CentersProvider provider,
  ) {
    final border = AppColors.borderOf(context);
    final surface = AppColors.backgroundOf(context);
    final heading = AppColors.headingOf(context);
    final categories = _safeCategories(context);

    Widget buildPill({
      required String label,
      required IconData icon,
      required bool selected,
      required VoidCallback onTap,
      Color activeColor = AppColors.primary,
    }) {
      return Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Material(
          color: selected ? activeColor.withValues(alpha: 0.14) : surface,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected ? activeColor : border,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: 13.5,
                    color: selected ? activeColor : heading,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? activeColor : heading,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 28,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          buildPill(
            label: 'Open now',
            icon: Icons.schedule_rounded,
            selected: _onlyOpenNow,
            onTap: () => setState(() => _onlyOpenNow = !_onlyOpenNow),
          ),
          buildPill(
            label: 'Urgent needs',
            icon: Icons.local_fire_department_rounded,
            selected: _onlyUrgentNeeds,
            activeColor: AppColors.warning,
            onTap: () => setState(() => _onlyUrgentNeeds = !_onlyUrgentNeeds),
          ),
          buildPill(
            label: 'Verified',
            icon: Icons.verified_rounded,
            selected: _onlyVerifiedPartners,
            onTap: () =>
                setState(() => _onlyVerifiedPartners = !_onlyVerifiedPartners),
          ),
          ...categories.take(5).map((cat) {
            final isSelected = provider.selectedCategoryIds.contains(cat.id);
            return buildPill(
              label: cat.name,
              icon: Icons.category_outlined,
              selected: isSelected,
              onTap: () {
                final next = List<int>.from(provider.selectedCategoryIds);
                if (isSelected) {
                  next.remove(cat.id);
                } else {
                  next.add(cat.id);
                }
                provider.applyFilters(
                  categoryIds: next,
                  radiusKm: provider.radiusKm,
                );
              },
            );
          }),
        ],
      ),
    );
  }

  Widget _buildSearchSuggestionsOverlay(
    BuildContext context,
    CentersProvider provider,
  ) {
    final query = _searchController.text;
    final places = _matchingPlaces(query);
    final centers = _matchingCenters(provider, query);
    if (places.isEmpty && centers.isEmpty) {
      return const SizedBox.shrink();
    }
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    return Material(
      elevation: 6,
      color: AppColors.cardOf(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 230),
        child: ListView(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          children: [
            ...places.map(
              (place) => ListTile(
                dense: true,
                leading: const Icon(
                  Icons.location_on_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
                title: Text(
                  place.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: heading,
                  ),
                ),
                subtitle: Text(
                  'Jump to Davao City area',
                  style: TextStyle(fontSize: 11, color: muted),
                ),
                onTap: () async {
                  _searchFocusNode.unfocus();
                  _searchController.clear();
                  setState(() => _showSearchDropdown = false);
                  await provider.setManualArea(place.label);
                  if (mounted) {
                    _focusMapOn(provider.currentLocation, zoom: 14.2);
                  }
                },
              ),
            ),
            ...centers.map(
              (center) => ListTile(
                dense: true,
                leading: const Icon(
                  Icons.volunteer_activism_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
                title: Text(
                  center.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: heading,
                  ),
                ),
                subtitle: Text(
                  center.areaLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: muted),
                ),
                onTap: () {
                  _searchFocusNode.unfocus();
                  setState(() => _showSearchDropdown = false);
                  provider.selectCenter(center);
                  _focusMapOn(LatLng(center.latitude, center.longitude));
                  _openCenter(center);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSheetBody(
    BuildContext context,
    CentersProvider provider,
    ScrollController scrollController,
    double sheetMaxHeight,
  ) {
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final border = AppColors.borderOf(context);
    final isExpanded = _sheetExtent >= 0.70;
    final visibleCenters = _applyQuickFilters(provider.centers);

    return Column(
      children: [
        MouseRegion(
          cursor: SystemMouseCursors.grab,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: (_) {
              if (_showSearchDropdown) {
                _searchFocusNode.unfocus();
                setState(() => _showSearchDropdown = false);
              }
            },
            onVerticalDragUpdate: (details) {
              if (!_sheetController.isAttached) return;
              final delta = -details.delta.dy / math.max(sheetMaxHeight, 200.0);
              final next =
                  (_sheetController.size + delta).clamp(_sheetMin, _sheetMax);
              _sheetController.jumpTo(next);
            },
            onVerticalDragEnd: (details) {
              _snapSheetAfterDrag(details.primaryVelocity ?? 0);
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 10, 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Nearby centers',
                          style: TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                            color: heading,
                          ),
                        ),
                      ),
                      Text(
                        'Within ${provider.radiusKm.toStringAsFixed(0)} km',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: muted,
                        ),
                      ),
                      const SizedBox(width: 2),
                      IconButton(
                        tooltip: isExpanded
                            ? 'Collapse nearby list'
                            : 'Expand nearby list',
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 32,
                          minHeight: 32,
                        ),
                        onPressed: _toggleSheetExpand,
                        icon: Icon(
                          isExpanded
                              ? Icons.keyboard_arrow_down_rounded
                              : Icons.keyboard_arrow_up_rounded,
                          color: muted,
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
            children: [
              if (provider.isLoading && provider.centers.isEmpty)
                const CenterListSkeleton(itemCount: 3)
              else if (provider.errorMessage != null &&
                  !provider.locationUnavailable &&
                  provider.centers.isEmpty)
                ErrorRetryView(
                  title: 'Having trouble connecting?',
                  message: provider.errorMessage!,
                  onRetry: () => provider.loadCenters(forceRefresh: true),
                )
              else if (visibleCenters.isEmpty)
                _EmptyCentersState(
                  radiusKm: provider.radiusKm,
                  onWiden: () => provider.widenSearch(),
                  onClear: () {
                    _searchController.clear();
                    setState(() {
                      _onlyOpenNow = false;
                      _onlyUrgentNeeds = false;
                      _onlyVerifiedPartners = false;
                    });
                    provider.clearFilters();
                  },
                )
              else ...[
                if (provider.errorMessage != null &&
                    !provider.locationUnavailable) ...[
                  ErrorRetryView(
                    title: 'Having trouble connecting?',
                    message: provider.errorMessage!,
                    onRetry: () => provider.loadCenters(forceRefresh: true),
                  ),
                  const SizedBox(height: 12),
                ],
                ...visibleCenters.map((center) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: CenterCard(
                      center: center,
                      isSelected: provider.selectedCenter?.id == center.id,
                      onTap: () {
                        provider.selectCenter(center);
                        _focusMapOn(LatLng(center.latitude, center.longitude));
                        _openCenter(center);
                      },
                      onRoute: () => _startRoute(provider, center),
                      onToggleSave: (widget.onToggleSave != null ||
                              _safeSavedProvider(context) != null)
                          ? () => _handleToggleSave(center, provider)
                          : null,
                    ),
                  );
                }),
                const SizedBox(height: 6),
                const SponsorAdBanner(preferredIndex: 0, compact: true),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _LiveUserLocationDot extends StatelessWidget {
  const _LiveUserLocationDot({required this.isLive});

  final bool isLive;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: isLive ? 60 : 46,
        height: isLive ? 60 : 46,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF1A73E8).withValues(alpha: isLive ? 0.22 : 0.16),
          border: Border.all(
            color: const Color(0xFF1A73E8).withValues(alpha: 0.45),
            width: 1.5,
          ),
        ),
        child: Center(
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: const Color(0xFF1A73E8),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [
                BoxShadow(color: Colors.black26, blurRadius: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MapControlFab extends StatelessWidget {
  const _MapControlFab({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.highlighted = false,
    this.iconColor,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool highlighted;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final bg = highlighted ? const Color(0xFF1A73E8) : AppColors.cardOf(context);
    final fg = highlighted ? Colors.white : (iconColor ?? AppColors.primary);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        elevation: 3,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 21, color: fg),
          ),
        ),
      ),
    );
  }
}

class _ActiveRouteBanner extends StatelessWidget {
  const _ActiveRouteBanner({
    required this.destination,
    required this.route,
    required this.isLoading,
    required this.onOpenExternal,
    required this.onClose,
  });

  final CenterModel destination;
  final dynamic route;
  final bool isLoading;
  final VoidCallback onOpenExternal;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final stepText = (route != null && route.steps.isNotEmpty)
        ? route.steps.first.instruction as String
        : 'Calculating route to ${destination.name}...';

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 12, offset: Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.navigation_rounded,
                  color: Color(0xFFBDF5D3), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  destination.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                icon: const Icon(Icons.close_rounded,
                    color: Colors.white70, size: 19),
                tooltip: 'End route',
                onPressed: onClose,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isLoading ? 'Finding road route...' : stepText,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0xFFE0F7E9), fontSize: 12.5),
          ),
          if (route != null) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${(route.durationMinutes as int)} min · ${(route.distanceKm as double).toStringAsFixed(1)} km',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFBDF5D3),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    minimumSize: const Size(0, 30),
                  ),
                  onPressed: onOpenExternal,
                  icon: const Icon(Icons.open_in_new_rounded, size: 15),
                  label: const Text(
                    'Google Maps',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CenterPinMarker extends StatelessWidget {
  const _CenterPinMarker({required this.center});

  final CenterModel center;

  IconData _iconForCenter() {
    final hay =
        '${center.name} ${center.organizationName} ${center.categories.map((c) => c.name).join(' ')}'
            .toLowerCase();
    if (hay.contains('pet') || hay.contains('animal') || hay.contains('hayop')) {
      return Icons.pets_rounded;
    }
    if (hay.contains('medical') || hay.contains('spmc') || hay.contains('clinic')) {
      return Icons.local_hospital_rounded;
    }
    if (hay.contains('school') || hay.contains('learning') || hay.contains('book')) {
      return Icons.school_rounded;
    }
    return Icons.volunteer_activism_rounded;
  }

  Color _colorForCenter() {
    final hay =
        '${center.name} ${center.organizationName} ${center.categories.map((c) => c.name).join(' ')}'
            .toLowerCase();
    if (hay.contains('pet') || hay.contains('animal') || hay.contains('hayop')) {
      return const Color(0xFF9C5700);
    }
    if (hay.contains('medical') || hay.contains('spmc') || hay.contains('clinic')) {
      return const Color(0xFFC23B2B);
    }
    if (hay.contains('school') || hay.contains('learning') || hay.contains('book')) {
      return const Color(0xFF1D62B8);
    }
    return AppColors.primary;
  }

  @override
  Widget build(BuildContext context) {
    final accent = _colorForCenter();
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardOf(context),
        shape: BoxShape.circle,
        border: Border.all(color: accent, width: 2.5),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 6)],
      ),
      child: Icon(_iconForCenter(), size: 20, color: accent),
    );
  }
}

class _SelectedMarkerPill extends StatelessWidget {
  const _SelectedMarkerPill({required this.center});

  final CenterModel center;

  @override
  Widget build(BuildContext context) {
    final dist = center.distanceKm != null
        ? '${center.distanceKm!.toStringAsFixed(1)} km'
        : center.barangay;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 8)],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.favorite_rounded,
            size: 14,
            color: Color(0xFFBDE08D),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              dist,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCentersState extends StatelessWidget {
  const _EmptyCentersState({
    required this.radiusKm,
    required this.onWiden,
    required this.onClear,
  });

  final double radiusKm;
  final VoidCallback onWiden;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final nextRadius = radiusKm < 5
        ? 5
        : (radiusKm < 10 ? 10 : (radiusKm < 25 ? 25 : 50));
    final canWiden = radiusKm < 50;
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.softSurfaceGradientOf(context),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          const Icon(Icons.search_rounded, size: 36, color: AppColors.primary),
          const SizedBox(height: 12),
          Text(
            'A little further\ncan do a lot of good.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: heading,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppMessages.noCentersFound,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: muted),
          ),
          const SizedBox(height: 16),
          if (canWiden) ...[
            GradientButton(
              onPressed: onWiden,
              icon: Icons.radar_rounded,
              label: 'Widen to $nextRadius km',
            ),
            const SizedBox(height: 10),
          ],
          OutlinedButton(
            onPressed: onClear,
            child: const Text('Clear filters'),
          ),
        ],
      ),
    );
  }
}
