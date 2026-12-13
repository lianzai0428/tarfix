import '../../../core/database/supabase_config.dart';
import '../../../core/enums/work_order_status.dart';
import '../models/work_order_history.dart';

class WorkOrderHistoryRepository {
  final _supabase = SupabaseConfig.client;

  Future<List<WorkOrderHistory>> fetchHistory(
      String workOrderId,
      ) async {
    final response = await _supabase
        .from('work_order_history')
        .select()
        .eq('work_order_id', workOrderId)
        .order('changed_at', ascending: false);

    return response
        .map((json) => WorkOrderHistory.fromJson(json))
        .toList();
  }

  Future<void> recordHistory({
    required String workOrderId,
    required WorkOrderStatus? oldStatus,
    required WorkOrderStatus newStatus,
    required String changedBy,
    String? note,
    String? oldTechnicianId,
    String? newTechnicianId,
  }) async {
    await _supabase.from('work_order_history').insert({
      'work_order_id': workOrderId,
      'old_status': oldStatus?.value,
      'new_status': newStatus.value,
      'changed_by': changedBy,
      'note': note,
      'old_technician_id': oldTechnicianId,
      'new_technician_id': newTechnicianId,
    });
  }
}