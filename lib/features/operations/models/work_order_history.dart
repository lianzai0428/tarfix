import '../../../core/enums/work_order_status.dart';

class WorkOrderHistory {
  final String historyId;
  final String workOrderId;
  final WorkOrderStatus? oldStatus;
  final WorkOrderStatus newStatus;
  final String changedBy;
  final String? note;
  final DateTime changedAt;
  final String? oldTechnicianId;
  final String? newTechnicianId;

  WorkOrderHistory({
    required this.historyId,
    required this.workOrderId,
    this.oldStatus,
    required this.newStatus,
    required this.changedBy,
    this.note,
    required this.changedAt,
    this.oldTechnicianId,
    this.newTechnicianId,
  });

  factory WorkOrderHistory.fromJson(
      Map<String, dynamic> json,
      ) {
    return WorkOrderHistory(
      historyId: json['history_id'] as String,
      workOrderId: json['work_order_id'] as String,
      oldStatus: json['old_status'] == null
          ? null
          : WorkOrderStatus.fromString(
        json['old_status'] as String,
      ),
      newStatus: WorkOrderStatus.fromString(
        json['new_status'] as String,
      ),
      changedBy: json['changed_by'] as String,
      note: json['note'] as String?,
      changedAt: DateTime.parse(
        json['changed_at'] as String,
      ),
      oldTechnicianId: json['old_technician_id'] as String?,
      newTechnicianId: json['new_technician_id'] as String?,
    );
  }


  bool get isReassignment =>
      oldTechnicianId != null &&
          newTechnicianId != null &&
          oldTechnicianId != newTechnicianId;
}