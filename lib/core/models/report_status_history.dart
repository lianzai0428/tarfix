import '../enums/maintenance_report_status.dart';

class ReportStatusHistory {
  final String historyId;
  final String reportId;
  final MaintenanceReportStatus? oldStatus;
  final MaintenanceReportStatus newStatus;
  final String changedBy;
  final String? note;
  final DateTime changedAt;

  ReportStatusHistory({
    required this.historyId,
    required this.reportId,
    this.oldStatus,
    required this.newStatus,
    required this.changedBy,
    this.note,
    required this.changedAt,
  });

  factory ReportStatusHistory.fromJson(
      Map<String, dynamic> json,
      ) {
    return ReportStatusHistory(
      historyId: json['history_id'] as String,
      reportId: json['report_id'] as String,
      oldStatus: json['old_status'] == null
          ? null
          : MaintenanceReportStatus.fromString(
        json['old_status'] as String,
      ),
      newStatus: MaintenanceReportStatus.fromString(
        json['new_status'] as String,
      ),
      changedBy: json['changed_by'] as String,
      note: json['note'] as String?,
      changedAt: DateTime.parse(
        json['changed_at'] as String,
      ),
    );
  }

}