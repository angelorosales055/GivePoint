import 'package:flutter/foundation.dart';
import '../core/constants/app_messages.dart';
import '../core/network/api_client.dart';
import '../models/center_model.dart';
import '../services/org_service.dart';

class OrgCentersProvider extends ChangeNotifier {
  OrgCentersProvider({required this._service});

  final OrgService _service;

  List<CenterModel> _centers = const [];
  List<CenterModel> _davaoMapCenters = const [];
  bool _isLoading = false;
  bool _isLoadingMap = false;
  bool _isSubmitting = false;
  String? _errorMessage;
  String? _mapError;
  String? _submitError;
  Map<String, List<String>> _fieldErrors = const {};

  List<CenterModel> get centers => _centers;
  List<CenterModel> get davaoMapCenters => _davaoMapCenters;
  bool get isLoading => _isLoading;
  bool get isLoadingMap => _isLoadingMap;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  String? get mapError => _mapError;
  String? get submitError => _submitError;
  Map<String, List<String>> get fieldErrors => _fieldErrors;

  String? fieldError(String field) {
    final list = _fieldErrors[field];
    return (list != null && list.isNotEmpty) ? list.first : null;
  }

  void clearErrors() {
    _submitError = null;
    _fieldErrors = const {};
    notifyListeners();
  }

  Future<void> loadCenters() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _centers = await _service.fetchMyCenters();
      _errorMessage = null;
    } on ApiException {
      _errorMessage = AppMessages.unableToLoadRegistrations;
    } catch (_) {
      _errorMessage = AppMessages.unableToLoadRegistrations;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<CenterModel?> submitCenter(CenterFormPayload payload) async {
    _isSubmitting = true;
    _submitError = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final created = await _service.submitCenter(payload);
      _centers = [created, ..._centers];
      return created;
    } on ApiException catch (e) {
      _submitError = e.message;
      _fieldErrors = e.fieldErrors;
      return null;
    } catch (e) {
      _submitError = e.toString();
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<CenterModel?> updateCenter(
    int centerId,
    CenterFormPayload payload,
  ) async {
    _isSubmitting = true;
    _submitError = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final updated = await _service.updateCenter(centerId, payload);
      _centers = _centers
          .map((c) => c.id == updated.id ? updated : c)
          .toList();
      return updated;
    } on ApiException catch (e) {
      _submitError = e.message;
      _fieldErrors = e.fieldErrors;
      return null;
    } catch (e) {
      _submitError = e.toString();
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<CenterModel?> deactivateCenter(int centerId) async {
    _isSubmitting = true;
    _submitError = null;
    notifyListeners();

    try {
      final updated = await _service.deactivateCenter(centerId);
      _centers = _centers
          .map((c) => c.id == updated.id ? updated : c)
          .toList();
      return updated;
    } on ApiException catch (e) {
      _submitError = e.message;
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> loadMapCenters() async {
    _isLoadingMap = true;
    _mapError = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _service.fetchMyCenters(),
        _service.fetchApprovedMapCenters(),
      ]);
      _centers = results[0];
      _davaoMapCenters = results[1];
      _mapError = null;
    } on ApiException catch (e) {
      _mapError = e.message;
    } catch (_) {
      _mapError = AppMessages.connectionError;
    } finally {
      _isLoadingMap = false;
      notifyListeners();
    }
  }

  void clear() {
    _centers = const [];
    _davaoMapCenters = const [];
    _errorMessage = null;
    _mapError = null;
    _submitError = null;
    _fieldErrors = const {};
    _isLoading = false;
    _isLoadingMap = false;
    _isSubmitting = false;
    notifyListeners();
  }
}
