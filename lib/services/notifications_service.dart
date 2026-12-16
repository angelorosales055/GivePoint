import '../core/network/api_client.dart';
import '../models/app_notification.dart';

class NotificationsResult {
  const NotificationsResult({
    required this.notifications,
    required this.unreadCount,
  });

  final List<AppNotification> notifications;
  final int unreadCount;
}

class NotificationsService {
  NotificationsService({required this._apiClient});

  final ApiClient _apiClient;

  Future<NotificationsResult> fetchNotifications() async {
    final response =
        await _apiClient.get<Map<String, dynamic>>('/notifications');
    final body = response.data ?? const {};
    final raw = body['data'] as List<dynamic>? ?? const [];
    final meta = body['meta'] as Map<String, dynamic>? ?? const {};

    final list = raw
        .whereType<Map<String, dynamic>>()
        .map(AppNotification.fromJson)
        .toList();

    return NotificationsResult(
      notifications: list,
      unreadCount: (meta['unread_count'] as num?)?.toInt() ??
          list.where((n) => !n.isRead).length,
    );
  }

  Future<AppNotification> markAsRead(int id) async {
    final response =
        await _apiClient.post<Map<String, dynamic>>('/notifications/$id/read');
    return AppNotification.fromJson(
      response.data?['data'] as Map<String, dynamic>,
    );
  }
}
