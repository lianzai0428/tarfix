class MaintenanceEvent {
  /// Initial UI options agreed with the team (also enforced by the database).
  static const categories = [
    'Inspection',
    'Preventive Maintenance',
    'Renovation',
    'Other',
  ];

  final String id;
  final String title;
  final String category;
  final String locationId;
  final DateTime startAt;
  final DateTime endAt;
  final String status; // scheduled | ongoing | ended | cancelled
  final String createdBy;

  const MaintenanceEvent({
    required this.id,
    required this.title,
    required this.category,
    required this.locationId,
    required this.startAt,
    required this.endAt,
    required this.status,
    required this.createdBy,
  });

  /// Status as it should be right now. Cancelled is manual and final; otherwise it
  /// follows the clock: scheduled -> ongoing (start passed) -> ended (end passed).
  String effectiveStatus([DateTime? now]) {
    if (status == 'cancelled') return 'cancelled';
    final t = now ?? DateTime.now();
    if (!t.isBefore(endAt)) return 'ended';
    if (!t.isBefore(startAt)) return 'ongoing';
    return 'scheduled';
  }

  factory MaintenanceEvent.fromJson(Map<String, dynamic> json) =>
      MaintenanceEvent(
        id: json['event_id'] as String,
        title: json['title'] as String,
        category: json['event_category'] as String,
        locationId: json['location_id'] as String,
        startAt: DateTime.parse(json['start_at'] as String).toLocal(),
        endAt: DateTime.parse(json['end_at'] as String).toLocal(),
        status: json['status'] as String,
        createdBy: json['created_by'] as String,
      );

  Map<String, dynamic> toJson() => {
        'event_id': id,
        'title': title,
        'event_category': category,
        'location_id': locationId,
        'start_at': startAt.toUtc().toIso8601String(),
        'end_at': endAt.toUtc().toIso8601String(),
        'status': status,
        'created_by': createdBy,
      };
}
