class AppNotification {
  final String notificationId;
  final String userId;
  final String? reportId;
  final String? workOrderId;
  final String title;
  final String message;
  final bool isRead;
  final DateTime createdAt;

  AppNotification({
    required this.notificationId,
    required this.userId,
    this.reportId,
    this.workOrderId,
    required this.title,
    required this.message,
    required this.isRead,
    required this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      notificationId: json['notification_id'] as String,
      userId: json['user_id'] as String,
      reportId: json['report_id'] as String?,
      workOrderId: json['work_order_id'] as String?,
      title: json['title'] as String,
      message: json['message'] as String,
      isRead: json['is_read'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}