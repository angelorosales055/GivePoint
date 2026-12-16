import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../core/network/api_client.dart';
import '../models/center_model.dart';

class ProofUploadFile {
  const ProofUploadFile({
    required this.name,
    required this.sizeBytes,
    this.path,
    this.bytes,
  });

  final String name;
  final int sizeBytes;
  final String? path;
  final Uint8List? bytes;

  Future<MultipartFile> toMultipartFile() async {
    if (bytes != null) {
      return MultipartFile.fromBytes(bytes!, filename: name);
    }
    if (path != null && path!.isNotEmpty) {
      return MultipartFile.fromFile(path!, filename: name);
    }
    throw StateError('ProofUploadFile has neither bytes nor path.');
  }
}

class CenterFormPayload {
  const CenterFormPayload({
    required this.name,
    required this.organizationName,
    required this.address,
    required this.barangay,
    required this.city,
    required this.latitude,
    required this.longitude,
    required this.contactNumber,
    required this.operatingDays,
    required this.opensAt,
    required this.closesAt,
    required this.categoryIds,
    this.urgentCategoryIds = const [],
    this.needsNote,
    this.proofFile,
    this.coverPhotoFile,
    this.removeCoverPhoto = false,
  });

  final String name;
  final String organizationName;
  final String address;
  final String barangay;
  final String city;
  final double latitude;
  final double longitude;
  final String contactNumber;
  final String operatingDays;
  final String opensAt;
  final String closesAt;
  final List<int> categoryIds;
  final List<int> urgentCategoryIds;
  final String? needsNote;
  final ProofUploadFile? proofFile;
  final ProofUploadFile? coverPhotoFile;
  final bool removeCoverPhoto;

  Map<String, dynamic> toMap() {
    return {
      'name': name.trim(),
      'organization_name': organizationName.trim(),
      'address': address.trim(),
      'barangay': barangay.trim(),
      'city': city.trim(),
      'latitude': latitude,
      'longitude': longitude,
      'contact_number': contactNumber.trim(),
      'operating_days': operatingDays.trim(),
      'opens_at': opensAt,
      'closes_at': closesAt,
      'categories': categoryIds,
      'urgent_categories': urgentCategoryIds,
      if (needsNote != null) 'needs_note': needsNote!.trim(),
    };
  }

  Future<FormData> toFormData({bool isPutOverride = false}) async {
    final formData = FormData();
    if (isPutOverride) {
      formData.fields.add(const MapEntry('_method', 'PUT'));
    }
    formData.fields.addAll([
      MapEntry('name', name.trim()),
      MapEntry('organization_name', organizationName.trim()),
      MapEntry('address', address.trim()),
      MapEntry('barangay', barangay.trim()),
      MapEntry('city', city.trim()),
      MapEntry('latitude', latitude.toString()),
      MapEntry('longitude', longitude.toString()),
      MapEntry('contact_number', contactNumber.trim()),
      MapEntry('operating_days', operatingDays.trim()),
      MapEntry('opens_at', opensAt),
      MapEntry('closes_at', closesAt),
      if (needsNote != null) MapEntry('needs_note', needsNote!.trim()),
      for (final id in categoryIds) MapEntry('categories[]', id.toString()),
      for (final id in urgentCategoryIds)
        MapEntry('urgent_categories[]', id.toString()),
    ]);

    if (proofFile != null) {
      formData.files.add(
        MapEntry('proof', await proofFile!.toMultipartFile()),
      );
    }
    if (coverPhotoFile != null) {
      formData.files.add(
        MapEntry('cover_photo', await coverPhotoFile!.toMultipartFile()),
      );
    }
    if (removeCoverPhoto) {
      formData.fields.add(const MapEntry('remove_cover_photo', 'true'));
    }

    return formData;
  }
}

class OrgService {
  OrgService({required this._apiClient});

  final ApiClient _apiClient;

  Future<List<CenterModel>> fetchMyCenters() async {
    final response =
        await _apiClient.get<Map<String, dynamic>>('/org/centers');
    final raw = response.data?['data'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(CenterModel.fromJson)
        .toList();
  }

  Future<List<CenterModel>> fetchApprovedMapCenters() async {
    final response =
        await _apiClient.get<Map<String, dynamic>>('/map/centers');
    final raw = response.data?['data'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(CenterModel.fromJson)
        .toList();
  }

  Future<CenterModel> submitCenter(CenterFormPayload payload) async {
    final formData = await payload.toFormData();
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/org/centers',
      data: formData,
    );
    return CenterModel.fromJson(
      response.data?['data'] as Map<String, dynamic>,
    );
  }

  Future<CenterModel> updateCenter(
    int centerId,
    CenterFormPayload payload,
  ) async {
    if (payload.proofFile != null ||
        payload.coverPhotoFile != null ||
        payload.removeCoverPhoto) {
      final formData = await payload.toFormData(isPutOverride: true);
      final response = await _apiClient.post<Map<String, dynamic>>(
        '/org/centers/$centerId',
        data: formData,
      );
      return CenterModel.fromJson(
        response.data?['data'] as Map<String, dynamic>,
      );
    }

    final response = await _apiClient.put<Map<String, dynamic>>(
      '/org/centers/$centerId',
      data: payload.toMap(),
    );
    return CenterModel.fromJson(
      response.data?['data'] as Map<String, dynamic>,
    );
  }

  Future<CenterModel> deactivateCenter(int centerId) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/org/centers/$centerId/deactivate',
    );
    return CenterModel.fromJson(
      response.data?['data'] as Map<String, dynamic>,
    );
  }
}
