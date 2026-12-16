import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class LocalNotificationService {
  static const MethodChannel _channel =
      MethodChannel('com.givepoint.app/local_notifications');

  bool get _isAndroidNative =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool> requestPermission() async {
    if (!_isAndroidNative) return false;
    try {
      final granted = await _channel.invokeMethod<bool>('requestPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> show({
    required int id,
    required String title,
    required String body,
    int? conversationId,
    String? senderName,
    String? apiBaseUrl,
    String? apiKey,
    String? authToken,
  }) async {
    if (!_isAndroidNative) return;
    try {
      await _channel.invokeMethod<void>('show', {
        'id': id,
        'title': title,
        'body': body,
        'conversationId': ?conversationId,
        'senderName': ?senderName,
        'apiBaseUrl': ?apiBaseUrl,
        'apiKey': ?apiKey,
        'authToken': ?authToken,
      });
    } catch (_) {
      // Safe no-op if platform channel is unavailable (e.g. unit tests).
    }
  }

  Future<void> clearConversation(int conversationId) async {
    if (!_isAndroidNative) return;
    try {
      await _channel.invokeMethod<void>('clearConversation', {
        'conversationId': conversationId,
      });
    } catch (_) {
      // Safe no-op in non-Android environments.
    }
  }

  Future<void> clearAll() async {
    if (!_isAndroidNative) return;
    try {
      await _channel.invokeMethod<void>('clearAll');
    } catch (_) {
      // Safe no-op in non-Android environments.
    }
  }
}
