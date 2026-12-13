import '../database/supabase_config.dart';
import '../enums/maintenance_report_status.dart';
import '../models/report_status_history.dart';

class ReportStatusHistoryRepository {
  final _supabase = SupabaseConfig.client;

  Future<List<ReportStatusHistory>> fetchHistory(
      String reportId,
      ) async {
    final response = await _supabase
        .from('report_status_history')
        .select()
        .eq('report_id', reportId)
        .order('changed_at', ascending: false);

    return response
        .map((json) => ReportStatusHistory.fromJson(json))
        .toList();
  }

  Future<void> recordHistory({
    required String reportId,
    required MaintenanceReportStatus? oldStatus,
    required MaintenanceReportStatus newStatus,
    required String changedBy,
    String? note,
  }) async {
    await _supabase
        .from('report_status_history')
        .insert({
      'report_id': reportId,
      'old_status': oldStatus?.value,
      'new_status': newStatus.value,
      'changed_by': changedBy,
      'note': note,
    });
  }
}