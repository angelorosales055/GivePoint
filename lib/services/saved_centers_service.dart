import '../core/network/api_client.dart';
import '../models/center_model.dart';

class SavedCentersService {
  SavedCentersService({required this._apiClient});

  final ApiClient _apiClient;

  Future<List<CenterModel>> fetchSavedCenters({
    double? lat,
    double? lng,
  }) async {
    final params = <String, dynamic>{};
    if (lat != null && lng != null) {
      params['lat'] = lat;
      params['lng'] = lng;
    }

    final response = await _apiClient.get<Map<String, dynamic>>(
      '/saved-centers',
      queryParameters: params.isEmpty ? null : params,
    );
    final raw = response.data?['data'] as List<dynamic>? ?? const [];
    return raw
        .whereType<Map<String, dynamic>>()
        .map(CenterModel.fromJson)
        .toList();
  }

  Future<CenterModel> saveCenter(int centerId) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/saved-centers/$centerId',
    );
    return CenterModel.fromJson(
      response.data?['data'] as Map<String, dynamic>,
    );
  }

  Future<void> removeSavedCenter(int centerId) async {
    await _apiClient.delete<void>('/saved-centers/$centerId');
  }
}
