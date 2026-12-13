import 'package:flutter/foundation.dart';

import '../database/supabase_config.dart';
import '../models/app_notification.dart';
import '../repositories/notification_repository.dart';

class NotificationProvider extends ChangeNotifier {
  final _repository = NotificationRepository();

  final _supabase = SupabaseConfig.client;

  List<AppNotification> _notifications = [];

  bool _isLoading = false;
  bool _isSaving = false;

  String? _error;
  String? _warning;

  bool _disposed = false;

  // queries and filters
  String _searchQuery = '';

  bool? _readFilter;

  //GETTERS

  List<AppNotification> get notifications => List.unmodifiable(_notifications);

  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;

  String? get error => _error;
  String? get warning => _warning;

  int get totalCount => _notifications.length;

  int get unreadCount => _notifications
      .where((notification) => !notification.isRead)
      .length;

  int get readCount => totalCount - unreadCount;

  bool get hasUnread => unreadCount > 0;

  String get searchQuery => _searchQuery;

  bool? get readFilter => _readFilter;

  List<AppNotification> get filteredNotifications {
    final query = _searchQuery.trim().toLowerCase();

    return _notifications.where((notification) {
      final searchableText = [
        notification.title,
        notification.message,
      ].join(' ').toLowerCase();

      final matchesSearch = query.isEmpty || searchableText.contains(query);

      final matchesRead =
          _readFilter == null || notification.isRead == _readFilter;

      return matchesSearch && matchesRead;
    }).toList();
  }

  //SETTERS
  void setSearchQuery(String value) {
    _searchQuery = value;
    _notify();
  }

  void setReadFilter(bool? value) {
    _readFilter = value;
    _notify();
  }

  void resetFilters() {
    _searchQuery = '';
    _readFilter = null;

    _notify();
  }


  String _requireUserId() {
    final userId = _supabase.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('Please log in first');
    }

    return userId;
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> _retrieveNotifications(
      String userId,
      ) async {
    final result =
    await _repository.fetchNotifications(userId);

    if (_disposed) return;

    if (_supabase.auth.currentUser?.id != userId) {
      throw Exception('User session has changed');
    }

    _notifications = result;
  }

  Future<void> loadNotifications() async {
    if (_isLoading || _isSaving || _disposed) return;

    _isLoading = true;
    _error = null;
    _warning = null;

    _notify();

    try {
      final userId = _requireUserId();

      await _retrieveNotifications(userId);
    } catch (e) {
      _notifications = [];
      _error = e.toString();
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<bool> _runAction(
      Future<void> Function(String userId) action,
      // wrapper function accepts current userid
  ) async {
    if (_isLoading || _isSaving || _disposed) {
      return false;
    }

    _isSaving = true;
    _error = null;
    _warning = null;

    _notify();

    try {
      final userId = _requireUserId();

      await action(userId);

      if (_disposed) return true;

      try {
        await _retrieveNotifications(userId);
      } catch (e) {
        _warning =
        'Operation succeeded, but refresh failed: $e';
      }

      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isSaving = false;
      _notify();
    }
  }

  Future<bool> markAsRead(
      String notificationId,
      ) {
    return _runAction(
          (userId) => _repository.markAsRead(
        notificationId: notificationId,
        userId: userId,
      ),
    );
  }

  Future<bool> markAllAsRead() {
    return _runAction(
          (userId) => _repository.markAllAsRead(userId),
    );
  }
}