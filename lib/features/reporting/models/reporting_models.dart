// Data models for the Reporting module (M1), aligned with Supabase and SQLite schemas.

class IssueCategoryItem {
  final String issueCategoryId;
  final String name;
  final String? description;

  IssueCategoryItem({
    required this.issueCategoryId,
    required this.name,
    this.description,
  });

  factory IssueCategoryItem.fromMap(Map<String, dynamic> map) {
    return IssueCategoryItem(
      issueCategoryId: map['issue_category_id'] as String,
      name: map['name'] as String,
      description: map['description'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'issue_category_id': issueCategoryId,
      'name': name,
      'description': description,
    };
  }
}

class LocationItem {
  final String locationId;
  final String campusId;
  final String? parentLocationId;
  final String name;
  final String locationType; // 'building' | 'floor' | 'room'
  final String status; // 'active' | 'inactive'

  LocationItem({
    required this.locationId,
    required this.campusId,
    this.parentLocationId,
    required this.name,
    required this.locationType,
    required this.status,
  });

  factory LocationItem.fromMap(Map<String, dynamic> map) {
    return LocationItem(
      locationId: map['location_id'] as String,
      campusId: map['campus_id'] as String,
      parentLocationId: map['parent_location_id'] as String?,
      name: map['name'] as String,
      locationType: map['location_type'] as String,
      status: map['status'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'location_id': locationId,
      'campus_id': campusId,
      'parent_location_id': parentLocationId,
      'name': name,
      'location_type': locationType,
      'status': status,
    };
  }
}

class AssetItem {
  final String assetId;
  final String assetCode;
  final String assetName;
  final String assetCategoryId;
  final String locationId;
  final String condition;
  final String lifecycleStatus;
  final bool isDeleted;

  AssetItem({
    required this.assetId,
    required this.assetCode,
    required this.assetName,
    required this.assetCategoryId,
    required this.locationId,
    required this.condition,
    required this.lifecycleStatus,
    this.isDeleted = false,
  });

  factory AssetItem.fromMap(Map<String, dynamic> map) {
    final rawDeleted = map['is_deleted'];
    final deleted = rawDeleted is bool ? rawDeleted : (rawDeleted == 1);

    return AssetItem(
      assetId: map['asset_id'] as String,
      assetCode: map['asset_code'] as String,
      assetName: map['asset_name'] as String,
      assetCategoryId: map['asset_category_id'] as String,
      locationId: map['location_id'] as String,
      condition: map['condition'] as String,
      lifecycleStatus: map['lifecycle_status'] as String,
      isDeleted: deleted,
    );
  }

  Map<String, dynamic> toSqliteMap() {
    return {
      'asset_id': assetId,
      'asset_code': assetCode,
      'asset_name': assetName,
      'asset_category_id': assetCategoryId,
      'location_id': locationId,
      'condition': condition,
      'lifecycle_status': lifecycleStatus,
      'is_deleted': isDeleted ? 1 : 0,
    };
  }
}

class MaintenanceReport {
  final String reportId;
  final String reportCode;
  final String reporterId;
  final String locationId;
  final String? assetId;
  final String issueCategoryId;
  final String title;
  final String description;
  final String priority; // 'normal' | 'high'
  final String currentStatus; // 'pending' | 'rejected' | 'in_progress' | 'resolved' | 'reopened' | 'closed' | 'cancelled'
  final DateTime reportedAt;
  final DateTime? resolvedAt;

  // Local SQLite sync state: 'synced' | 'pending_create' | 'pending_update'
  final String syncStatus;

  // Optional display labels resolved via local joins
  final String? locationName;
  final String? assetName;
  final String? categoryName;

  MaintenanceReport({
    required this.reportId,
    required this.reportCode,
    required this.reporterId,
    required this.locationId,
    this.assetId,
    required this.issueCategoryId,
    required this.title,
    required this.description,
    this.priority = 'normal',
    this.currentStatus = 'pending',
    required this.reportedAt,
    this.resolvedAt,
    this.syncStatus = 'synced',
    this.locationName,
    this.assetName,
    this.categoryName,
  });

  factory MaintenanceReport.fromMap(
      Map<String, dynamic> map, {
        String defaultSyncStatus = 'synced',
      }) {
    return MaintenanceReport(
      reportId: map['report_id'] as String,
      reportCode: map['report_code'] as String,
      reporterId: map['reporter_id'] as String,
      locationId: map['location_id'] as String,
      assetId: map['asset_id'] as String?,
      issueCategoryId: map['issue_category_id'] as String,
      title: map['title'] as String,
      description: map['description'] as String,
      priority: (map['priority'] as String?) ?? 'normal',
      currentStatus: (map['current_status'] as String?) ?? 'pending',
      reportedAt: DateTime.parse(map['reported_at'] as String),
      resolvedAt: map['resolved_at'] != null
          ? DateTime.parse(map['resolved_at'] as String)
          : null,
      syncStatus: (map['sync_status'] as String?) ?? defaultSyncStatus,
      locationName: map['location_name'] as String?,
      assetName: map['asset_name'] as String?,
      categoryName: map['category_name'] as String?,
    );
  }

  // Payload formatted for Supabase public.maintenance_reports insert
  Map<String, dynamic> toSupabaseInsertMap() {
    return {
      'report_id': reportId,
      'report_code': reportCode,
      'reporter_id': reporterId,
      'location_id': locationId,
      'asset_id': assetId,
      'issue_category_id': issueCategoryId,
      'title': title,
      'description': description,
      'priority': priority,
      'current_status': currentStatus,
      'reported_at': reportedAt.toUtc().toIso8601String(),
    };
  }

  // Row formatted for local SQLite storage
  Map<String, dynamic> toSqliteMap() {
    return {
      'report_id': reportId,
      'report_code': reportCode,
      'reporter_id': reporterId,
      'location_id': locationId,
      'asset_id': assetId,
      'issue_category_id': issueCategoryId,
      'title': title,
      'description': description,
      'priority': priority,
      'current_status': currentStatus,
      'reported_at': reportedAt.toUtc().toIso8601String(),
      'resolved_at': resolvedAt?.toUtc().toIso8601String(),
      'sync_status': syncStatus,
    };
  }
}

class ReportStatusHistoryItem {
  final String historyId;
  final String reportId;
  final String? oldStatus;
  final String newStatus;
  final String changedBy;
  final String? note;
  final DateTime changedAt;

  ReportStatusHistoryItem({
    required this.historyId,
    required this.reportId,
    this.oldStatus,
    required this.newStatus,
    required this.changedBy,
    this.note,
    required this.changedAt,
  });

  factory ReportStatusHistoryItem.fromMap(Map<String, dynamic> map) {
    return ReportStatusHistoryItem(
      historyId: map['history_id'] as String,
      reportId: map['report_id'] as String,
      oldStatus: map['old_status'] as String?,
      newStatus: map['new_status'] as String,
      changedBy: map['changed_by'] as String,
      note: map['note'] as String?,
      changedAt: DateTime.parse(map['changed_at'] as String),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'history_id': historyId,
      'report_id': reportId,
      'old_status': oldStatus,
      'new_status': newStatus,
      'changed_by': changedBy,
      'note': note,
      'changed_at': changedAt.toUtc().toIso8601String(),
    };
  }
}

class ReportDraft {
  final String draftId;
  final String userId;
  final String? locationId;
  final String? assetId;
  final String? issueCategoryId;
  final String title;
  final String description;
  final DateTime updatedAt;

  ReportDraft({
    required this.draftId,
    required this.userId,
    this.locationId,
    this.assetId,
    this.issueCategoryId,
    this.title = '',
    this.description = '',
    required this.updatedAt,
  });

  factory ReportDraft.fromMap(Map<String, dynamic> map) {
    return ReportDraft(
      draftId: map['draft_id'] as String,
      userId: map['user_id'] as String,
      locationId: map['location_id'] as String?,
      assetId: map['asset_id'] as String?,
      issueCategoryId: map['issue_category_id'] as String?,
      title: (map['title'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }

  Map<String, dynamic> toSqliteMap() {
    return {
      'draft_id': draftId,
      'user_id': userId,
      'location_id': locationId,
      'asset_id': assetId,
      'issue_category_id': issueCategoryId,
      'title': title,
      'description': description,
      'updated_at': updatedAt.toUtc().toIso8601String(),
    };
  }
}

class NotificationItem {
  final String notificationId;
  final String userId;
  final String? reportId;
  final String? workOrderId;
  final String title;
  final String message;
  final bool isRead;
  final DateTime createdAt;

  NotificationItem({
    required this.notificationId,
    required this.userId,
    this.reportId,
    this.workOrderId,
    required this.title,
    required this.message,
    this.isRead = false,
    required this.createdAt,
  });

  factory NotificationItem.fromMap(Map<String, dynamic> map) {
    final rawRead = map['is_read'];
    final read = rawRead is bool ? rawRead : (rawRead == 1);

    return NotificationItem(
      notificationId: map['notification_id'] as String,
      userId: map['user_id'] as String,
      reportId: map['report_id'] as String?,
      workOrderId: map['work_order_id'] as String?,
      title: map['title'] as String,
      message: map['message'] as String,
      isRead: read,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, dynamic> toSqliteMap() {
    return {
      'notification_id': notificationId,
      'user_id': userId,
      'report_id': reportId,
      'work_order_id': workOrderId,
      'title': title,
      'message': message,
      'is_read': isRead ? 1 : 0,
      'created_at': createdAt.toUtc().toIso8601String(),
    };
  }
}