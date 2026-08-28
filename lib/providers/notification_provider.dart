import 'package:flutter/material.dart';
import '../models/app_notification_model.dart';
import '../models/paginated.dart';
import '../services/api_client.dart';
import '../services/api_service.dart';
import '../utils/parsing.dart';

/// Backs the topbar bell + notification history screen. Kept as a static
/// [instance] alongside the normal ChangeNotifierProvider registration so
/// FcmService (which has no BuildContext - it runs from a top-level push
/// handler) can bump the unread count the instant a push arrives in the
/// foreground, without waiting for the next full fetch from the server.
class NotificationProvider extends ChangeNotifier {
  static NotificationProvider? instance;

  final ApiService _apiService = ApiService();

  NotificationProvider() {
    instance = this;
  }

  List<AppNotification> _notifications = [];
  PageMeta _meta = PageMeta();
  int _unreadCount = 0;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _error;

  List<AppNotification> get notifications => _notifications;
  int get unreadCount => _unreadCount;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _meta.hasMore;
  String? get error => _error;

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await _apiService.getNotifications();
      _notifications = result.items;
      _meta = result.meta;
      _unreadCount = asInt(result.meta.summary?['unread_count']);
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Could not load notifications: $e';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (!hasMore || _isLoadingMore) return;
    _isLoadingMore = true;
    notifyListeners();

    try {
      final result = await _apiService.getNotifications(page: _meta.currentPage + 1);
      _notifications = [..._notifications, ...result.items];
      _meta = result.meta;
    } catch (_) {
      // Keep existing list.
    }

    _isLoadingMore = false;
    notifyListeners();
  }

  /// Lightweight refresh for the bell badge - called on app start/login and
  /// whenever the dashboard is revisited, without loading the full list.
  Future<void> refreshUnreadCount() async {
    try {
      _unreadCount = await _apiService.getUnreadNotificationCount();
      notifyListeners();
    } catch (_) {
      // Keep last known count.
    }
  }

  /// Called by FcmService right after it displays a foreground push -
  /// reflects the new notification immediately instead of waiting for a
  /// server round-trip.
  void bumpUnread() {
    _unreadCount++;
    notifyListeners();
  }

  Future<void> markRead(AppNotification notification) async {
    if (notification.isRead) return;
    final index = _notifications.indexWhere((n) => n.id == notification.id);
    if (index != -1) {
      _notifications[index] = AppNotification(
        id: notification.id,
        title: notification.title,
        body: notification.body,
        type: notification.type,
        saleId: notification.saleId,
        isRead: true,
        createdAt: notification.createdAt,
      );
      if (_unreadCount > 0) _unreadCount--;
      notifyListeners();
    }

    try {
      await _apiService.markNotificationRead(notification.id);
    } catch (_) {
      // Local state already reflects "read" - not worth reverting over a
      // network hiccup on a best-effort read receipt.
    }
  }

  Future<void> markAllRead() async {
    if (_notifications.isEmpty && _unreadCount == 0) return;
    _notifications = _notifications
        .map((n) => AppNotification(
              id: n.id,
              title: n.title,
              body: n.body,
              type: n.type,
              saleId: n.saleId,
              isRead: true,
              createdAt: n.createdAt,
            ))
        .toList();
    _unreadCount = 0;
    notifyListeners();

    try {
      await _apiService.markAllNotificationsRead();
    } catch (_) {
      // Best-effort, same as markRead.
    }
  }
}
