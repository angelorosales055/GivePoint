import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../core/network/api_client.dart';
import '../models/center_model.dart';
import '../models/user.dart';
import 'org_service.dart';

class AdminOverviewStats {
  const AdminOverviewStats({
    required this.pendingRegistrations,
    required this.totalListings,
    required this.totalUsers,
  });

  final int pendingRegistrations;
  final int totalListings;
  final int totalUsers;

  factory AdminOverviewStats.fromJson(Map<String, dynamic> json) {
    return AdminOverviewStats(
      pendingRegistrations:
          (json['pending_registrations'] as num?)?.toInt() ?? 0,
      totalListings: (json['total_listings'] as num?)?.toInt() ?? 0,
      totalUsers: (json['total_users'] as num?)?.toInt() ?? 0,
    );
  }
}

class RegistrationVerification {
  const RegistrationVerification({
    required this.passed,
    required this.requiredDetailsComplete,
    required this.contactFormatValid,
    required this.operatingHoursValid,
    required this.proofAttached,
    required this.noDuplicateFound,
  });

  final bool passed;
  final bool requiredDetailsComplete;
  final bool contactFormatValid;
  final bool operatingHoursValid;
  final bool proofAttached;
  final bool noDuplicateFound;

  factory RegistrationVerification.fromJson(Map<String, dynamic> json) {
    final checks = json['checks'] as Map<String, dynamic>? ?? const {};
    return RegistrationVerification(
      passed: json['passed'] as bool? ?? false,
      requiredDetailsComplete:
          checks['required_details_complete'] as bool? ?? false,
      contactFormatValid: checks['contact_format_valid'] as bool? ?? false,
      operatingHoursValid: checks['operating_hours_valid'] as bool? ?? false,
      proofAttached: checks['proof_attached'] as bool? ?? false,
      noDuplicateFound: checks['no_duplicate_found'] as bool? ?? false,
    );
  }
}

class RegistrationDetailResult {
  const RegistrationDetailResult({
    required this.center,
    required this.verification,
  });

  final CenterModel center;
  final RegistrationVerification verification;

  factory RegistrationDetailResult.fromJson(Map<String, dynamic> json) {
    return RegistrationDetailResult(
      center: CenterModel.fromJson(json),
      verification: json['verification'] is Map<String, dynamic>
          ? RegistrationVerification.fromJson(
              json['verification'] as Map<String, dynamic>,
            )
          : const RegistrationVerification(
              passed: false,
              requiredDetailsComplete: false,
              contactFormatValid: false,
              operatingHoursValid: false,
              proofAttached: false,
              noDuplicateFound: false,
            ),
    );
  }
}

class AdminService {
  AdminService({required this._apiClient});

  final ApiClient _apiClient;

  Future<AdminOverviewStats> fetchOverview() async {
    final response =
        await _apiClient.get<Map<String, dynamic>>('/admin/overview');
    return AdminOverviewStats.fromJson(
      response.data?['data'] as Map<String, dynamic>,
    );
  }

  Future<List<RegistrationDetailResult>> fetchRegistrations({
    String status = 'pending',
    String? query,
  }) async {
    final params = <String, dynamic>{'status': status};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    final response = await _apiClient.get<Map<String, dynamic>>(
      '/admin/registrations',
      queryParameters: params,
    );
    final raw = response.data?['data'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(RegistrationDetailResult.fromJson)
        .toList();
  }

  Future<RegistrationDetailResult> fetchRegistrationDetail(int id) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      '/admin/registrations/$id',
    );
    return RegistrationDetailResult.fromJson(
      response.data?['data'] as Map<String, dynamic>,
    );
  }

  Future<Uint8List> fetchProofBytes(int centerId) async {
    final response = await _apiClient.rawDio.get<List<int>>(
      '/admin/registrations/$centerId/proof',
      options: Options(responseType: ResponseType.bytes),
    );
    return Uint8List.fromList(response.data ?? const []);
  }

  Future<RegistrationDetailResult> approveRegistration(int id) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/admin/registrations/$id/approve',
    );
    return RegistrationDetailResult.fromJson(
      response.data?['data'] as Map<String, dynamic>,
    );
  }

  Future<RegistrationDetailResult> rejectRegistration(
    int id,
    String reason,
  ) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/admin/registrations/$id/reject',
      data: {'reason': reason.trim()},
    );
    return RegistrationDetailResult.fromJson(
      response.data?['data'] as Map<String, dynamic>,
    );
  }

  Future<List<CenterModel>> fetchListings({
    String status = 'all',
    String? query,
  }) async {
    final params = <String, dynamic>{'status': status};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    final response = await _apiClient.get<Map<String, dynamic>>(
      '/admin/listings',
      queryParameters: params,
    );
    final raw = response.data?['data'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(CenterModel.fromJson)
        .toList();
  }

  Future<CenterModel> updateListing(
    int id,
    CenterFormPayload payload,
  ) async {
    final response = await _apiClient.put<Map<String, dynamic>>(
      '/admin/listings/$id',
      data: payload.toMap(),
    );
    return CenterModel.fromJson(
      response.data?['data'] as Map<String, dynamic>,
    );
  }

  Future<void> removeListing(int id) async {
    await _apiClient.delete<void>('/admin/listings/$id');
  }

  Future<List<UserModel>> fetchUsers({
    String role = 'all',
    String? query,
  }) async {
    final params = <String, dynamic>{'role': role};
    if (query != null && query.trim().isNotEmpty) {
      params['q'] = query.trim();
    }
    final response = await _apiClient.get<Map<String, dynamic>>(
      '/admin/users',
      queryParameters: params,
    );
    final raw = response.data?['data'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(UserModel.fromJson)
        .toList();
  }

  Future<UserModel> suspendUser(int id) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/admin/users/$id/suspend',
    );
    return UserModel.fromJson(
      response.data?['data'] as Map<String, dynamic>,
    );
  }

  Future<UserModel> reactivateUser(int id) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/admin/users/$id/reactivate',
    );
    return UserModel.fromJson(
      response.data?['data'] as Map<String, dynamic>,
    );
  }

  Future<void> deleteUser(int id) async {
    await _apiClient.delete<void>('/admin/users/$id');
  }
}
