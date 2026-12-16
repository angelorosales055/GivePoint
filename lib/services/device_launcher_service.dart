import 'package:url_launcher/url_launcher.dart';

class DeviceLauncherService {
  Future<bool> openDirections({
    required double latitude,
    required double longitude,
    required String label,
  }) async {
    final googleMapsUri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude',
    );
    if (await canLaunchUrl(googleMapsUri)) {
      return launchUrl(googleMapsUri, mode: LaunchMode.externalApplication);
    }

    final geoUri = Uri.parse(
      'geo:$latitude,$longitude?q=$latitude,$longitude(${Uri.encodeComponent(label)})',
    );
    if (await canLaunchUrl(geoUri)) {
      return launchUrl(geoUri, mode: LaunchMode.externalApplication);
    }

    return false;
  }

  Future<bool> callPhone(String phoneNumber) async {
    final cleaned = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');
    if (cleaned.isEmpty) return false;
    final telUri = Uri(scheme: 'tel', path: cleaned);
    if (await canLaunchUrl(telUri)) {
      return launchUrl(telUri);
    }
    return false;
  }
}
