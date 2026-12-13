import '../enums/announcement_target_type.dart';

class Announcement {
  final String announcementId;
  final String title;
  final String message;
  final String category;
  final String? eventId;
  final AnnouncementTargetType targetType;
  final String? targetId;
  final String? targetCampusName;
  final DateTime publishedAt;
  final String createdBy;

  Announcement({
    required this.announcementId,
    required this.title,
    required this.message,
    required this.category,
    this.eventId,
    required this.targetType,
    this.targetId,
    this.targetCampusName,
    required this.publishedAt,
    required this.createdBy,
  });

  factory Announcement.fromJson(Map<String, dynamic> json) {
    return Announcement(
      announcementId: json['announcement_id'] as String,
      title: json['title'] as String,
      message: json['message'] as String,
      category: json['category'] as String,
      eventId: json['event_id'] as String?,
      targetType: AnnouncementTargetType.values.byName(
        json['target_type'] as String,
      ),
      targetId: json['target_id'] as String?,
      targetCampusName: json['campuses']?['campus_name'] as String?,
      publishedAt: DateTime.parse(
        json['published_at'] as String,
      ),
      createdBy: json['created_by'] as String,
    );
  }


  bool isForCampus(String? campusId) {
    return targetType == AnnouncementTargetType.all ||
        (campusId != null && targetId == campusId);
  }
}