import '../database/supabase_config.dart';
import '../models/app_notification.dart';

class NotificationRepository {
  final _supabase = SupabaseConfig.client;

  Future<List<AppNotification>> fetchNotifications(
      String userId,
      ) async {
    final response = await _supabase
        .from('notifications')
        .select()
        .eq('user_id', userId)
        .order('created_at', ascending: false);

    return response
        .map((json) => AppNotification.fromJson(json))
        .toList();
  }

  Future<void> createNotification({
    required String userId,
    required String title,
    required String message,
    String? reportId,
    String? workOrderId,
  }) async {
    await _supabase.from('notifications').insert({
      'user_id': userId,
      'title': title,
      'message': message,
      'report_id': reportId,
      'work_order_id': workOrderId,
    });
  }

  Future<void> markAsRead({
    required String notificationId,
    required String userId,
  }) async {
    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('notification_id', notificationId)
        .eq('user_id', userId);
  }

  Future<void> markAllAsRead(String userId) async {
    await _supabase
        .from('notifications')
        .update({'is_read': true})
        .eq('user_id', userId)
        .eq('is_read', false);
  }
}