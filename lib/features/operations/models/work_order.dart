import '../../../core/enums/priority.dart';
import '../../../core/enums/work_order_status.dart';

class WorkOrder {
  final String workOrderId;
  final String workOrderCode;
  final String? reportId;
  final String? eventId;
  final String instructions;
  final Priority priority;
  final String? technicianId;
  final WorkOrderStatus status;
  final DateTime? dueAt;
  final String createdBy;
  final DateTime createdAt;
  final DateTime? startedAt;
  final DateTime? completedAt;

  WorkOrder({
    required this.workOrderId,
    required this.workOrderCode,
    this.reportId,
    this.eventId,
    required this.instructions,
    required this.priority,
    this.technicianId,
    required this.status,
    this.dueAt,
    required this.createdBy,
    required this.createdAt,
    this.startedAt,
    this.completedAt,
  });

  factory WorkOrder.fromJson(Map<String, dynamic> json) {
    return WorkOrder(
      workOrderId: json['work_order_id'] as String,
      workOrderCode: json['work_order_code'] as String,
      reportId: json['report_id'] as String?,
      eventId: json['event_id'] as String?,
      instructions: json['instructions'] as String,
      priority: Priority.values.byName(
        json['priority'] as String,
      ),
      technicianId: json['technician_id'] as String?,
      status: WorkOrderStatus.fromString(
        json['status'] as String,
      ),
      dueAt: json['due_at'] == null
          ? null
          : DateTime.parse(json['due_at'] as String),
      createdBy: json['created_by'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      startedAt: json['started_at'] == null
          ? null
          : DateTime.parse(json['started_at'] as String),
      completedAt: json['completed_at'] == null
          ? null
          : DateTime.parse(json['completed_at'] as String),
    );
  }

  bool get isActive {
    return status == WorkOrderStatus.pending ||
        status == WorkOrderStatus.assigned ||
        status == WorkOrderStatus.inProgress ||
        status == WorkOrderStatus.awaitingVerification;
  }

  bool get isOverdue {
    return isActive &&
        dueAt != null &&
        dueAt!.isBefore(DateTime.now());
  }

}