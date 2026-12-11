import '../../../core/enums/maintenance_outcome.dart';

class MaintenanceRecord {
  final String maintenanceRecordId;
  final String workOrderId;
  final String technicianId;
  final String findings;
  final String? faultCause;
  final String actionTaken;
  final MaintenanceOutcome outcome;
  final String? evidencePath;
  final DateTime recordedAt;

  MaintenanceRecord({
    required this.maintenanceRecordId,
    required this.workOrderId,
    required this.technicianId,
    required this.findings,
    this.faultCause,
    required this.actionTaken,
    required this.outcome,
    this.evidencePath,
    required this.recordedAt,
  });

  factory MaintenanceRecord.fromJson(
      Map<String, dynamic> json,
      ) {
    return MaintenanceRecord(
      maintenanceRecordId:
      json['maintenance_record_id'] as String,
      workOrderId: json['work_order_id'] as String,
      technicianId: json['technician_id'] as String,
      findings: json['findings'] as String,
      faultCause: json['fault_cause'] as String?,
      actionTaken: json['action_taken'] as String,
      outcome: MaintenanceOutcome.fromString(
        json['outcome'] as String,
      ),
      evidencePath: json['evidence_path'] as String?,
      recordedAt: DateTime.parse(
        json['recorded_at'] as String,
      ),
    );
  }

  bool get hasEvidence =>
      evidencePath != null &&
          evidencePath!.trim().isNotEmpty;
}