import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/constants/app_messages.dart';
import '../core/network/api_client.dart';
import '../models/center_model.dart';
import '../services/offline_cache_service.dart';
import '../services/saved_centers_service.dart';

class SaveActionResult {
  const SaveActionResult({
    required this.success,
    required this.isSaved,
    required this.message,
  });

  final bool success;
  final bool isSaved;
  final String message;
}

class SavedCentersProvider extends ChangeNotifier {
  SavedCentersProvider({
    required this._service,
    OfflineCacheService? offlineCache,
  }) : _offlineCache = offlineCache ?? OfflineCacheService();

  final SavedCentersService _service;
  final OfflineCacheService _offlineCache;

  List<CenterModel> _savedCenters = const [];
  bool _isLoading = false;
  bool _isOfflineCache = false;
  String? _errorMessage;

  List<CenterModel> get savedCenters => _savedCenters;
  bool get isLoading => _isLoading;
  bool get isOfflineCache => _isOfflineCache;
  String? get errorMessage => _errorMessage;

  bool isCenterSaved(int centerId) =>
      _savedCenters.any((c) => c.id == centerId);

  Future<void> loadSavedCenters({double? lat, double? lng}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _savedCenters = await _service.fetchSavedCenters(lat: lat, lng: lng);
      _isOfflineCache = false;
      _errorMessage = null;
      unawaited(_offlineCache.saveSavedCenters(_savedCenters));
    } on ApiException catch (e) {
      if (e.isConnectivityError) {
        final cached = await _offlineCache.readSavedCenters();
        if (cached.isNotEmpty) {
          _savedCenters = cached;
          _isOfflineCache = true;
          _errorMessage = null;
        } else {
          _isOfflineCache = false;
          _errorMessage = AppMessages.connectionError;
        }
      } else {
        _isOfflineCache = false;
        _errorMessage = e.message;
      }
    } catch (e) {
      _isOfflineCache = false;
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<SaveActionResult> saveCenter(CenterModel center) async {
    try {
      final saved = await _service.saveCenter(center.id);
      if (!_savedCenters.any((c) => c.id == saved.id)) {
        _savedCenters = [saved.copyWith(isSaved: true), ..._savedCenters];
      }
      _isOfflineCache = false;
      notifyListeners();
      unawaited(_offlineCache.saveSavedCenters(_savedCenters));
      return const SaveActionResult(
        success: true,
        isSaved: true,
        message: 'Center saved.',
      );
    } on ApiException catch (e) {
      return SaveActionResult(
        success: false,
        isSaved: e.message == AppMessages.centerAlreadySaved,
        message: e.message,
      );
    }
  }

  Future<SaveActionResult> removeSavedCenter(int centerId) async {
    try {
      await _service.removeSavedCenter(centerId);
      _savedCenters = _savedCenters.where((c) => c.id != centerId).toList();
      notifyListeners();
      unawaited(_offlineCache.saveSavedCenters(_savedCenters));
      return const SaveActionResult(
        success: true,
        isSaved: false,
        message: 'Center removed from saved list.',
      );
    } on ApiException catch (e) {
      return SaveActionResult(
        success: false,
        isSaved: isCenterSaved(centerId),
        message: e.message,
      );
    }
  }

  Future<SaveActionResult> toggleSave(CenterModel center) async {
    if (center.isSaved || isCenterSaved(center.id)) {
      return removeSavedCenter(center.id);
    }
    return saveCenter(center);
  }

  void removeLocal(int centerId) {
    _savedCenters = _savedCenters.where((c) => c.id != centerId).toList();
    notifyListeners();
  }

  void clear() {
    _savedCenters = const [];
    _errorMessage = null;
    _isLoading = false;
    _isOfflineCache = false;
    unawaited(_offlineCache.clearSavedCenters());
    notifyListeners();
  }
}
