import 'package:latlong2/latlong.dart';

class PhLocationPreset {
  const PhLocationPreset({
    required this.label,
    required this.coordinates,
    required this.aliases,
  });

  final String label;
  final LatLng coordinates;
  final List<String> aliases;
}

class PhLocations {
  PhLocations._();

  // Default map center: Davao City, Philippines
  static const LatLng defaultCenter = LatLng(7.0731, 125.6128);
  static const String defaultAreaLabel = 'Davao City';
  static const double defaultSearchRadiusKm = 10.0;

  static const List<PhLocationPreset> presets = [
    PhLocationPreset(
      label: 'Talomo, Davao City',
      coordinates: LatLng(7.0518, 125.5655),
      aliases: ['talomo', 'mcarthur'],
    ),
    PhLocationPreset(
      label: 'Ma-a, Davao City',
      coordinates: LatLng(7.0894, 125.5902),
      aliases: ['ma-a', 'maa', 'maa road', 'maharlika'],
    ),
    PhLocationPreset(
      label: 'Matina Crossing, Davao City',
      coordinates: LatLng(7.0642, 125.5791),
      aliases: ['matina', 'matina crossing', 'shrine hills'],
    ),
    PhLocationPreset(
      label: 'Poblacion, Davao City',
      coordinates: LatLng(7.0644, 125.6079),
      aliases: ['poblacion', 'san pedro', 'city hall', 'downtown davao'],
    ),
    PhLocationPreset(
      label: 'Bajada, Davao City',
      coordinates: LatLng(7.0992, 125.6197),
      aliases: ['bajada', 'spmc', 'jp laurel'],
    ),
    PhLocationPreset(
      label: 'Obrero, Davao City',
      coordinates: LatLng(7.0815, 125.6143),
      aliases: ['obrero', 'inigo', 'iñigo'],
    ),
    PhLocationPreset(
      label: 'Buhangin, Davao City',
      coordinates: LatLng(7.1142, 125.6224),
      aliases: ['buhangin'],
    ),
    PhLocationPreset(
      label: 'Cabantian, Davao City',
      coordinates: LatLng(7.1361, 125.6248),
      aliases: ['cabantian', 'indangan'],
    ),
    PhLocationPreset(
      label: 'Lanang, Davao City',
      coordinates: LatLng(7.1086, 125.6378),
      aliases: ['lanang', 'sm lanang'],
    ),
    PhLocationPreset(
      label: 'Sasa, Davao City',
      coordinates: LatLng(7.1246, 125.6572),
      aliases: ['sasa', 'davao airport', 'panacan'],
    ),
    PhLocationPreset(
      label: 'Matina Aplaya, Davao City',
      coordinates: LatLng(7.0472, 125.5964),
      aliases: ['matina aplaya', 'ecoland', 'quimpo'],
    ),
    PhLocationPreset(
      label: 'Bangkal, Davao City',
      coordinates: LatLng(7.0628, 125.5579),
      aliases: ['bangkal', 'catalunan'],
    ),
    PhLocationPreset(
      label: 'Catalunan Grande, Davao City',
      coordinates: LatLng(7.0785, 125.5356),
      aliases: ['catalunan grande', 'catalunan pequeno', 'catalunan pequeño'],
    ),
    PhLocationPreset(
      label: 'Toril, Davao City',
      coordinates: LatLng(7.0185, 125.4981),
      aliases: ['toril', 'saavedra', 'bago aplaya', 'bago gallera'],
    ),
    PhLocationPreset(
      label: 'Mintal, Davao City',
      coordinates: LatLng(7.0902, 125.5015),
      aliases: ['mintal', 'tugbok'],
    ),
    PhLocationPreset(
      label: 'Agdao, Davao City',
      coordinates: LatLng(7.0872, 125.6266),
      aliases: ['agdao', 'lapu-lapu'],
    ),
    PhLocationPreset(
      label: 'Bucana, Davao City',
      coordinates: LatLng(7.0558, 125.6111),
      aliases: ['bucana', '76-a', 'sandawa'],
    ),
    PhLocationPreset(
      label: 'Tibungco, Davao City',
      coordinates: LatLng(7.1972, 125.6476),
      aliases: ['tibungco', 'bunawan', 'lasang'],
    ),
    PhLocationPreset(
      label: 'Calinan, Davao City',
      coordinates: LatLng(7.1870, 125.4519),
      aliases: ['calinan'],
    ),
    PhLocationPreset(
      label: 'Davao City',
      coordinates: LatLng(7.0731, 125.6128),
      aliases: ['davao city', 'davao', 'dvo'],
    ),
    PhLocationPreset(
      label: 'UP Village, Quezon City',
      coordinates: LatLng(14.6476, 121.0598),
      aliases: ['up village', 'quezon city', 'qc'],
    ),
  ];

  static String _normalize(String text) {
    return text
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[,.\s]+'), ' ')
        .trim();
  }

  static String _stripHyphens(String text) {
    return _normalize(text).replaceAll('-', '');
  }

  static bool _isGenericCityPreset(PhLocationPreset preset) {
    return preset.label == defaultAreaLabel;
  }

  static PhLocationPreset? matchPreset(
    String input, {
    bool allowGenericCityFallback = true,
  }) {
    final normalized = _normalize(input);
    final dehyphenated = _stripHyphens(input);
    if (normalized.isEmpty) return null;

    // 1. Exact label match first (e.g. "Ma-a, Davao City", "Maa, Davao City", "Davao City")
    for (final preset in presets) {
      if (!allowGenericCityFallback && _isGenericCityPreset(preset)) continue;
      if (_normalize(preset.label) == normalized ||
          _stripHyphens(preset.label) == dehyphenated) {
        return preset;
      }
    }

    // 2. Specific barangay / district alias match BEFORE generic "Davao City"
    //    so "Maa, Davao City" or "Talomo, Davao City" always beats "Davao City".
    PhLocationPreset? bestMatch;
    int bestAliasLen = 0;
    for (final preset in presets) {
      if (_isGenericCityPreset(preset)) continue;
      for (final alias in preset.aliases) {
        final normAlias = _normalize(alias);
        final dehyphAlias = _stripHyphens(alias);
        final matched = normalized.contains(normAlias) ||
            dehyphenated.contains(dehyphAlias);
        if (matched && normAlias.length > bestAliasLen) {
          bestMatch = preset;
          bestAliasLen = normAlias.length;
        }
      }
    }
    if (bestMatch != null) return bestMatch;

    // 3. Partial match on specific barangay prefix only (never match ", Davao City" suffix)
    for (final preset in presets) {
      if (_isGenericCityPreset(preset)) continue;
      final brgyPart = _normalize(preset.label.split(',').first);
      final brgyDehyphen = _stripHyphens(preset.label.split(',').first);
      if (brgyPart.contains(normalized) ||
          brgyDehyphen.contains(dehyphenated)) {
        return preset;
      }
    }

    // 4. Generic city fallback ("Davao City") only when no specific barangay matched
    if (allowGenericCityFallback) {
      for (final preset in presets) {
        if (!_isGenericCityPreset(preset)) continue;
        for (final alias in preset.aliases) {
          if (normalized.contains(alias)) return preset;
        }
      }
    }
    return null;
  }
}
