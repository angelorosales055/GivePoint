import 'package:flutter/foundation.dart';
import '../core/constants/app_messages.dart';
import '../core/network/api_client.dart';
import '../models/app_notification.dart';
import '../services/notifications_service.dart';

class NotificationsProvider extends ChangeNotifier {
  NotificationsProvider({required this._service});

  final NotificationsService _service;

  List<AppNotification> _notifications = const [];
  int _unreadCount = 0;
  bool _isLoading = false;
  String? _errorMessage;

  List<AppNotification> get notifications => _notifications;
  int get unreadCount => _unreadCount;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<bool> loadNotifications({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      final res = await _service.fetchNotifications();
      _notifications = res.notifications;
      _unreadCount = res.unreadCount;
      _errorMessage = null;
      return true;
    } on ApiException catch (e) {
      if (!silent) {
        _errorMessage =
            e.isConnectivityError ? AppMessages.connectionError : e.message;
      }
      return false;
    } catch (e) {
      if (!silent) {
        _errorMessage = e.toString();
      }
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> markAsRead(int id) async {
    try {
      final updated = await _service.markAsRead(id);
      _notifications = _notifications
          .map((n) => n.id == id ? updated : n)
          .toList();
      _unreadCount = _notifications.where((n) => !n.isRead).length;
      notifyListeners();
    } catch (_) {
      // Ignore transient mark-read failure.
    }
  }

  void clear() {
    _notifications = const [];
    _unreadCount = 0;
    _errorMessage = null;
    _isLoading = false;
    notifyListeners();
  }
}
