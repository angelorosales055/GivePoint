import '../core/network/api_client.dart';
import '../models/center_model.dart';

class CentersPageResult {
  const CentersPageResult({
    required this.centers,
    required this.total,
    required this.currentPage,
    required this.lastPage,
    required this.radiusKm,
  });

  final List<CenterModel> centers;
  final int total;
  final int currentPage;
  final int lastPage;
  final double radiusKm;
}

class CentersService {
  CentersService({required this._apiClient});

  final ApiClient _apiClient;

  Future<CentersPageResult> fetchNearbyCenters({
    required double lat,
    required double lng,
    required double radiusKm,
    String? query,
    List<int> categoryIds = const [],
    int page = 1,
    int perPage = 20,
  }) async {
    final params = <String, dynamic>{
      'lat': lat,
      'lng': lng,
      'radius': radiusKm,
      'page': page,
      'per_page': perPage,
    };

    final trimmedQuery = query?.trim() ?? '';
    if (trimmedQuery.isNotEmpty) {
      params['q'] = trimmedQuery;
    }
    if (categoryIds.isNotEmpty) {
      params['categories[]'] = categoryIds;
    }

    final response = await _apiClient.get<Map<String, dynamic>>(
      '/centers',
      queryParameters: params,
    );

    final body = response.data ?? const {};
    final rawList = body['data'] as List<dynamic>? ?? const [];
    final meta = body['meta'] as Map<String, dynamic>? ?? const {};

    return CentersPageResult(
      centers: rawList
          .whereType<Map<String, dynamic>>()
          .map(CenterModel.fromJson)
          .toList(),
      total: (meta['total'] as num?)?.toInt() ?? rawList.length,
      currentPage: (meta['current_page'] as num?)?.toInt() ?? page,
      lastPage: (meta['last_page'] as num?)?.toInt() ?? 1,
      radiusKm: (meta['radius_km'] as num?)?.toDouble() ?? radiusKm,
    );
  }

  Future<CenterModel> fetchCenterDetail(
    int id, {
    double? lat,
    double? lng,
  }) async {
    final params = <String, dynamic>{};
    if (lat != null && lng != null) {
      params['lat'] = lat;
      params['lng'] = lng;
    }

    final response = await _apiClient.get<Map<String, dynamic>>(
      '/centers/$id',
      queryParameters: params.isEmpty ? null : params,
    );

    final data = response.data?['data'] as Map<String, dynamic>;
    return CenterModel.fromJson(data);
  }
}
