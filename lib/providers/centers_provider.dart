import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import '../core/constants/app_messages.dart';
import '../core/constants/ph_locations.dart';
import '../core/network/api_client.dart';
import '../models/center_model.dart';
import '../services/centers_service.dart';
import '../services/location_service.dart';
import '../services/routing_service.dart';

class CentersProvider extends ChangeNotifier {
  CentersProvider({
    required this._centersService,
    required this._locationService,
    RoutingService? routingService,
  }) : _routingService = routingService ?? RoutingService();

  final CentersService _centersService;
  final LocationService _locationService;
  final RoutingService _routingService;

  LatLng _currentLocation = PhLocations.defaultCenter;
  String _areaLabel = PhLocations.defaultAreaLabel;
  double _radiusKm = PhLocations.defaultSearchRadiusKm;
  String _searchQuery = '';
  List<int> _selectedCategoryIds = const [];

  List<CenterModel> _centers = const [];
  final Map<String, List<CenterModel>> _cache = {};
  CenterModel? _selectedCenter;

  // Live tracking & in-app navigation route state
  StreamSubscription<LatLng>? _gpsSub;
  bool _isLiveTracking = false;
  CenterModel? _routeDestination;
  NavigationRoute? _activeRoute;
  bool _isLoadingRoute = false;
  bool _isRefreshingRoute = false;
  int _routeRequestSeq = 0;

  bool _hasInitializedLocation = false;
  bool _locationUnavailable = false;
  bool _isLoading = false;
  String? _errorMessage;
  bool _isConnectivityError = false;

  LatLng get currentLocation => _currentLocation;
  String get areaLabel => _areaLabel;
  double get radiusKm => _radiusKm;
  String get searchQuery => _searchQuery;
  List<int> get selectedCategoryIds => _selectedCategoryIds;
  List<CenterModel> get centers => _centers;
  CenterModel? get selectedCenter => _selectedCenter;
  bool get isLiveTracking => _isLiveTracking;
  CenterModel? get routeDestination => _routeDestination;
  NavigationRoute? get activeRoute => _activeRoute;
  bool get isLoadingRoute => _isLoadingRoute;
  bool get hasInitializedLocation => _hasInitializedLocation;
  bool get locationUnavailable => _locationUnavailable;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  bool get isConnectivityError => _isConnectivityError;

  bool get hasActiveFilters =>
      _searchQuery.trim().isNotEmpty || _selectedCategoryIds.isNotEmpty;

  String get _cacheKey =>
      '${_currentLocation.latitude.toStringAsFixed(3)}:${_currentLocation.longitude.toStringAsFixed(3)}:${_radiusKm.toStringAsFixed(1)}:${_searchQuery.trim().toLowerCase()}:${_selectedCategoryIds.join(',')}';

  Future<void> initializeLocationAndLoad() async {
    if (_hasInitializedLocation && _centers.isNotEmpty) return;
    await detectGpsAndLoad();
  }

  Future<bool> detectGpsAndLoad() async {
    _isLoading = true;
    _errorMessage = null;
    _isConnectivityError = false;
    notifyListeners();

    try {
      final detected = await _locationService.detectCurrentLocation();
      _currentLocation = detected.coordinates;
      _areaLabel = detected.label;
      _locationUnavailable = false;
      _hasInitializedLocation = true;
      await _fetchCentersInternal();
      return true;
    } on LocationUnavailableException catch (e) {
      _locationUnavailable = true;
      _hasInitializedLocation = true;
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> toggleLiveTracking({
    void Function(LatLng location)? onPositionUpdate,
  }) async {
    if (_isLiveTracking) {
      await stopLiveTracking();
      return false;
    }
    final ok = await detectGpsAndLoad();
    if (!ok) return false;
    _isLiveTracking = true;
    notifyListeners();
    try {
      await _gpsSub?.cancel();
      _gpsSub = _locationService.watchPositionStream().listen(
        (pos) {
          _currentLocation = pos;
          onPositionUpdate?.call(pos);
          if (_routeDestination != null) {
            _refreshActiveRouteQuietly();
          }
          notifyListeners();
        },
        onError: (_) {
          // Keep last known position cleanly if GPS stream pauses.
        },
      );
    } catch (_) {
      // Safe fallback when stream is unavailable (e.g., unit tests).
    }
    return true;
  }

  Future<void> stopLiveTracking() async {
    await _gpsSub?.cancel();
    _gpsSub = null;
    if (_isLiveTracking) {
      _isLiveTracking = false;
      notifyListeners();
    }
  }

  Future<void> startRouteTo(CenterModel center) async {
    final seq = ++_routeRequestSeq;
    _routeDestination = center;
    _selectedCenter = center;
    _isLoadingRoute = true;
    notifyListeners();

    try {
      final route = await _routingService.fetchRoute(
        origin: _currentLocation,
        destination: LatLng(center.latitude, center.longitude),
      );
      if (_routeRequestSeq != seq || _routeDestination?.id != center.id) {
        return;
      }
      _activeRoute = route;
    } finally {
      if (_routeRequestSeq == seq) {
        _isLoadingRoute = false;
        notifyListeners();
      }
    }
  }

  Future<void> _refreshActiveRouteQuietly() async {
    final dest = _routeDestination;
    if (dest == null || _isLoadingRoute || _isRefreshingRoute) return;
    final seq = _routeRequestSeq;
    _isRefreshingRoute = true;
    try {
      final route = await _routingService.fetchRoute(
        origin: _currentLocation,
        destination: LatLng(dest.latitude, dest.longitude),
      );
      if (_routeRequestSeq != seq || _routeDestination?.id != dest.id) {
        return;
      }
      _activeRoute = route;
      notifyListeners();
    } catch (_) {
      // Keep existing route if silent refresh fails.
    } finally {
      _isRefreshingRoute = false;
    }
  }

  void clearRoute() {
    _routeRequestSeq++;
    _routeDestination = null;
    _activeRoute = null;
    _isLoadingRoute = false;
    _isRefreshingRoute = false;
    notifyListeners();
  }

  Future<void> setManualArea(String areaText) async {
    await stopLiveTracking();
    _isLoading = true;
    _errorMessage = null;
    _isConnectivityError = false;
    notifyListeners();

    try {
      final resolved = await _locationService.resolveArea(areaText);
      _currentLocation = resolved.coordinates;
      _areaLabel = resolved.label;
      _locationUnavailable = false;
      _hasInitializedLocation = true;
      if (_routeDestination != null) {
        _refreshActiveRouteQuietly();
      }
      await _fetchCentersInternal();
    } on LocationUnavailableException catch (e) {
      _locationUnavailable = true;
      _errorMessage = e.message;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setSearchQuery(String query) async {
    _searchQuery = query;
    await loadCenters();
  }

  Future<void> applyFilters({
    required List<int> categoryIds,
    required double radiusKm,
  }) async {
    _selectedCategoryIds = List.unmodifiable(categoryIds);
    _radiusKm = radiusKm;
    await loadCenters();
  }

  Future<void> widenSearch() async {
    final nextRadius = _radiusKm < 5
        ? 5.0
        : (_radiusKm < 10 ? 10.0 : (_radiusKm < 25 ? 25.0 : 50.0));
    _radiusKm = nextRadius;
    await loadCenters();
  }

  Future<void> clearFilters() async {
    _searchQuery = '';
    _selectedCategoryIds = const [];
    _radiusKm = PhLocations.defaultSearchRadiusKm;
    await loadCenters();
  }

  void selectCenter(CenterModel? center) {
    _selectedCenter = center;
    notifyListeners();
  }

  void updateSavedFlag(int centerId, bool isSaved) {
    _centers = _centers
        .map((c) => c.id == centerId ? c.copyWith(isSaved: isSaved) : c)
        .toList();
    for (final key in _cache.keys.toList()) {
      _cache[key] = _cache[key]!
          .map((c) => c.id == centerId ? c.copyWith(isSaved: isSaved) : c)
          .toList();
    }
    if (_selectedCenter?.id == centerId) {
      _selectedCenter = _selectedCenter!.copyWith(isSaved: isSaved);
    }
    notifyListeners();
  }

  void removeCenterLocally(int centerId) {
    _centers = _centers.where((c) => c.id != centerId).toList();
    if (_selectedCenter?.id == centerId) {
      _selectedCenter = null;
    }
    if (_routeDestination?.id == centerId) {
      clearRoute();
    }
    notifyListeners();
  }

  Future<void> loadCenters({bool forceRefresh = false}) async {
    _isLoading = true;
    _errorMessage = null;
    _isConnectivityError = false;
    if (!forceRefresh && _cache.containsKey(_cacheKey)) {
      _centers = _cache[_cacheKey]!;
    }
    notifyListeners();
    await _fetchCentersInternal();
  }

  Future<void> _fetchCentersInternal() async {
    try {
      final result = await _centersService.fetchNearbyCenters(
        lat: _currentLocation.latitude,
        lng: _currentLocation.longitude,
        radiusKm: _radiusKm,
        query: _searchQuery,
        categoryIds: _selectedCategoryIds,
      );
      _centers = result.centers;
      _cache[_cacheKey] = result.centers;
      if (_selectedCenter != null &&
          !_centers.any((c) => c.id == _selectedCenter!.id)) {
        _selectedCenter = null;
      }
      _errorMessage = null;
      _isConnectivityError = false;
    } on ApiException catch (e) {
      _errorMessage =
          e.isConnectivityError ? AppMessages.connectionError : e.message;
      _isConnectivityError = e.isConnectivityError;
    } catch (e) {
      _errorMessage = e.toString();
      _isConnectivityError = false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void reset() {
    _gpsSub?.cancel();
    _gpsSub = null;
    _isLiveTracking = false;
    _routeRequestSeq++;
    _routeDestination = null;
    _activeRoute = null;
    _isLoadingRoute = false;
    _isRefreshingRoute = false;
    _currentLocation = PhLocations.defaultCenter;
    _areaLabel = PhLocations.defaultAreaLabel;
    _centers = const [];
    _cache.clear();
    _selectedCenter = null;
    _searchQuery = '';
    _selectedCategoryIds = const [];
    _radiusKm = PhLocations.defaultSearchRadiusKm;
    _locationUnavailable = false;
    _hasInitializedLocation = false;
    _errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _gpsSub?.cancel();
    super.dispose();
  }
}
