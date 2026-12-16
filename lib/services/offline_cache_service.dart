import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/center_model.dart';

class OfflineCacheService {
  OfflineCacheService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _savedCentersKey = 'givepoint_cached_saved_centers_v1';

  final FlutterSecureStorage _storage;

  Future<void> saveSavedCenters(List<CenterModel> centers) async {
    try {
      final encoded = jsonEncode(centers.map((c) => c.toJson()).toList());
      await _storage.write(key: _savedCentersKey, value: encoded);
    } catch (_) {
      // Safe no-op in headless widget tests or restricted storage environments.
    }
  }

  Future<List<CenterModel>> readSavedCenters() async {
    try {
      final raw = await _storage.read(key: _savedCentersKey);
      if (raw == null || raw.trim().isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map((e) => CenterModel.fromJson(e).copyWith(isSaved: true))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> clearSavedCenters() async {
    try {
      await _storage.delete(key: _savedCentersKey);
    } catch (_) {
      // Ignore storage cleanup errors.
    }
  }
}
