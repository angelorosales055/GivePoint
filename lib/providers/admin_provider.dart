import 'package:flutter/foundation.dart';
import '../core/constants/app_messages.dart';
import '../core/network/api_client.dart';
import '../models/center_model.dart';
import '../models/user.dart';
import '../services/admin_service.dart';
import '../services/org_service.dart';

class AdminProvider extends ChangeNotifier {
  AdminProvider({required this._service});

  final AdminService _service;

  AdminOverviewStats _overview = const AdminOverviewStats(
    pendingRegistrations: 0,
    totalListings: 0,
    totalUsers: 0,
  );
  List<RegistrationDetailResult> _registrations = const [];
  String _registrationStatusFilter = 'pending';
  String _registrationQuery = '';

  List<CenterModel> _listings = const [];
  String _listingStatusFilter = 'all';
  String _listingQuery = '';

  List<UserModel> _users = const [];
  String _userRoleFilter = 'all';
  String _userQuery = '';

  bool _isLoadingOverview = false;
  bool _isLoadingRegistrations = false;
  bool _isLoadingListings = false;
  bool _isLoadingUsers = false;
  bool _isMutating = false;

  String? _overviewError;
  String? _registrationsError;
  String? _listingsError;
  String? _usersError;
  String? _actionError;
  Map<String, List<String>> _fieldErrors = const {};

  AdminOverviewStats get overview => _overview;
  List<RegistrationDetailResult> get registrations => _registrations;
  String get registrationStatusFilter => _registrationStatusFilter;
  String get registrationQuery => _registrationQuery;

  List<CenterModel> get listings => _listings;
  String get listingStatusFilter => _listingStatusFilter;
  String get listingQuery => _listingQuery;

  List<UserModel> get users => _users;
  String get userRoleFilter => _userRoleFilter;
  String get userQuery => _userQuery;

  bool get isLoadingOverview => _isLoadingOverview;
  bool get isLoadingRegistrations => _isLoadingRegistrations;
  bool get isLoadingListings => _isLoadingListings;
  bool get isLoadingUsers => _isLoadingUsers;
  bool get isMutating => _isMutating;

  String? get overviewError => _overviewError;
  String? get registrationsError => _registrationsError;
  String? get listingsError => _listingsError;
  String? get usersError => _usersError;
  String? get actionError => _actionError;
  Map<String, List<String>> get fieldErrors => _fieldErrors;

  String? fieldError(String field) {
    final list = _fieldErrors[field];
    return (list != null && list.isNotEmpty) ? list.first : null;
  }

  void clearActionErrors() {
    if (_actionError != null || _fieldErrors.isNotEmpty) {
      _actionError = null;
      _fieldErrors = const {};
      notifyListeners();
    }
  }

  Future<void> loadOverview() async {
    _isLoadingOverview = true;
    _overviewError = null;
    notifyListeners();

    try {
      _overview = await _service.fetchOverview();
      _overviewError = null;
    } on ApiException catch (e) {
      _overviewError =
          e.isConnectivityError ? AppMessages.connectionError : e.message;
    } catch (e) {
      _overviewError = e.toString();
    } finally {
      _isLoadingOverview = false;
      notifyListeners();
    }
  }

  Future<void> loadRegistrations({String? status, String? query}) async {
    if (status != null) _registrationStatusFilter = status;
    if (query != null) _registrationQuery = query;
    _isLoadingRegistrations = true;
    _registrationsError = null;
    notifyListeners();

    try {
      _registrations = await _service.fetchRegistrations(
        status: _registrationStatusFilter,
        query: _registrationQuery,
      );
      _registrationsError = null;
    } on ApiException catch (e) {
      _registrationsError =
          e.isConnectivityError ? AppMessages.connectionError : e.message;
    } catch (e) {
      _registrationsError = e.toString();
    } finally {
      _isLoadingRegistrations = false;
      notifyListeners();
    }
  }

  Future<RegistrationDetailResult?> fetchRegistrationDetail(int id) async {
    try {
      return await _service.fetchRegistrationDetail(id);
    } on ApiException catch (e) {
      _actionError = e.message;
      notifyListeners();
      return null;
    }
  }

  Future<Uint8List?> fetchProofBytes(int centerId) async {
    try {
      return await _service.fetchProofBytes(centerId);
    } catch (_) {
      return null;
    }
  }

  Future<RegistrationDetailResult?> approveRegistration(int id) async {
    _isMutating = true;
    _actionError = null;
    notifyListeners();

    try {
      final result = await _service.approveRegistration(id);
      await Future.wait([
        loadOverview(),
        loadRegistrations(),
        if (_listings.isNotEmpty) loadListings(),
      ]);
      return result;
    } on ApiException catch (e) {
      _actionError = e.message;
      return null;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  Future<RegistrationDetailResult?> rejectRegistration(
    int id,
    String reason,
  ) async {
    if (reason.trim().isEmpty) {
      _actionError = AppMessages.blankRejectionReason;
      notifyListeners();
      return null;
    }

    _isMutating = true;
    _actionError = null;
    notifyListeners();

    try {
      final result = await _service.rejectRegistration(id, reason);
      await Future.wait([
        loadOverview(),
        loadRegistrations(),
        if (_listings.isNotEmpty) loadListings(),
      ]);
      return result;
    } on ApiException catch (e) {
      _actionError = e.message;
      return null;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  Future<void> loadListings({String? status, String? query}) async {
    if (status != null) _listingStatusFilter = status;
    if (query != null) _listingQuery = query;
    _isLoadingListings = true;
    _listingsError = null;
    notifyListeners();

    try {
      _listings = await _service.fetchListings(
        status: _listingStatusFilter,
        query: _listingQuery,
      );
      _listingsError = null;
    } on ApiException catch (e) {
      _listingsError =
          e.isConnectivityError ? AppMessages.connectionError : e.message;
    } catch (e) {
      _listingsError = e.toString();
    } finally {
      _isLoadingListings = false;
      notifyListeners();
    }
  }

  Future<CenterModel?> updateListing(
    int id,
    CenterFormPayload payload,
  ) async {
    _isMutating = true;
    _actionError = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final updated = await _service.updateListing(id, payload);
      _listings =
          _listings.map((c) => c.id == updated.id ? updated : c).toList();
      return updated;
    } on ApiException catch (e) {
      _actionError = e.message;
      _fieldErrors = e.fieldErrors;
      return null;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  Future<bool> removeListing(int id) async {
    _isMutating = true;
    _actionError = null;
    notifyListeners();

    try {
      await _service.removeListing(id);
      _listings = _listings.where((c) => c.id != id).toList();
      await loadOverview();
      return true;
    } on ApiException catch (e) {
      _actionError = e.message;
      return false;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  Future<void> loadUsers({String? role, String? query}) async {
    if (role != null) _userRoleFilter = role;
    if (query != null) _userQuery = query;
    _isLoadingUsers = true;
    _usersError = null;
    notifyListeners();

    try {
      _users = await _service.fetchUsers(
        role: _userRoleFilter,
        query: _userQuery,
      );
      _usersError = null;
    } on ApiException catch (e) {
      _usersError =
          e.isConnectivityError ? AppMessages.connectionError : e.message;
    } catch (e) {
      _usersError = e.toString();
    } finally {
      _isLoadingUsers = false;
      notifyListeners();
    }
  }

  Future<UserModel?> suspendUser(int id) async {
    _isMutating = true;
    _actionError = null;
    notifyListeners();

    try {
      final updated = await _service.suspendUser(id);
      _users = _users.map((u) => u.id == updated.id ? updated : u).toList();
      return updated;
    } on ApiException catch (e) {
      _actionError = e.message;
      return null;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  Future<UserModel?> reactivateUser(int id) async {
    _isMutating = true;
    _actionError = null;
    notifyListeners();

    try {
      final updated = await _service.reactivateUser(id);
      _users = _users.map((u) => u.id == updated.id ? updated : u).toList();
      return updated;
    } on ApiException catch (e) {
      _actionError = e.message;
      return null;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  Future<bool> deleteUser(int id) async {
    _isMutating = true;
    _actionError = null;
    notifyListeners();

    try {
      await _service.deleteUser(id);
      _users = _users.where((u) => u.id != id).toList();
      await Future.wait([
        loadOverview(),
        if (_listings.isNotEmpty) loadListings(),
      ]);
      return true;
    } on ApiException catch (e) {
      _actionError = e.message;
      return false;
    } finally {
      _isMutating = false;
      notifyListeners();
    }
  }

  void clear() {
    _overview = const AdminOverviewStats(
      pendingRegistrations: 0,
      totalListings: 0,
      totalUsers: 0,
    );
    _registrations = const [];
    _listings = const [];
    _users = const [];
    _overviewError = null;
    _registrationsError = null;
    _listingsError = null;
    _usersError = null;
    _actionError = null;
    _fieldErrors = const {};
    notifyListeners();
  }
}
