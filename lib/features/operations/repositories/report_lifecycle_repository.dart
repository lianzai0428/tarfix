import '../../../core/database/supabase_config.dart';
import '../../../core/enums/maintenance_report_status.dart';
import '../../../core/repositories/report_status_history_repository.dart';
import '../../../core/repositories/notification_repository.dart';
import '../../../core/utils/auth_helper.dart';
import '../../../core/utils/input_helper.dart';
import 'work_order_repository.dart';

//admin side report control lifecycle
class ReportLifecycleRepository {
  final _supabase = SupabaseConfig.client;
  final _workOrderRepository = WorkOrderRepository();
  final _reportHistoryRepository = ReportStatusHistoryRepository();
  final _notificationRepository = NotificationRepository();

  //helper function to validate valid state transitions
  Future<void> _transitionReport({
    required String reportId,
    required MaintenanceReportStatus newStatus,
    String? note,
  }) async {
    final adminId = await AuthHelper.requireAdmin();
    final transitionNote = InputHelper.nullIfEmpty(note);

    // Retrieve report
    final report = await _supabase
        .from('maintenance_reports')
        .select('report_code, reporter_id, current_status')
        .eq('report_id', reportId)
        .maybeSingle();

    if (report == null) {
      throw Exception('Maintenance report not found');
    }

    final oldStatus = MaintenanceReportStatus.fromString(
      report['current_status'] as String,
    );

    final reporterId = report['reporter_id'] as String;
    final reportCode = report['report_code'] as String;

    // Retrieve historical and active WorkOrders
    final orders =
    await _workOrderRepository.fetchSourceWorkOrders(
      reportId: reportId,
    );

    if (orders.any((order) => order.isActive)) {
      throw Exception(
        'Report still has an active WorkOrder',
      );
    }

    late final String notificationTitle;
    late final String notificationMessage;

    // Validate requested transition
    switch (newStatus) {
      case MaintenanceReportStatus.rejected:
        if (oldStatus != MaintenanceReportStatus.pending ||
            orders.isNotEmpty) {
          throw Exception(
            'Only pending reports without WorkOrder '
                'history can be rejected',
          );
        }

        notificationTitle = 'Maintenance report rejected';
        notificationMessage = '$reportCode has been rejected.';
        break;

      case MaintenanceReportStatus.cancelled:
        if (oldStatus != MaintenanceReportStatus.pending &&
            oldStatus != MaintenanceReportStatus.inProgress &&
            oldStatus != MaintenanceReportStatus.reopened) {
          throw Exception(
            'Report cannot be cancelled in its current status',
          );
        }

        notificationTitle = 'Maintenance report cancelled';
        notificationMessage = '$reportCode has been cancelled.';
        break;

      case MaintenanceReportStatus.reopened:
        if (oldStatus != MaintenanceReportStatus.resolved) {
          throw Exception(
            'Only resolved reports can be reopened',
          );
        }

        notificationTitle = 'Maintenance report reopened';
        notificationMessage = '$reportCode has been reopened '
            'for further maintenance.';
        break;

      case MaintenanceReportStatus.closed:
        if (oldStatus != MaintenanceReportStatus.resolved) {
          throw Exception(
            'Only resolved reports can be closed',
          );
        }

        notificationTitle = 'Maintenance report closed';
        notificationMessage = '$reportCode has been officially closed.';
        break;

      default:
        throw Exception('Unsupported report transition');
    }

    // Require reason except for official closure
    if (newStatus != MaintenanceReportStatus.closed &&
        transitionNote == null) {
      throw Exception('Reason is required');
    }

    // Update report
    final updated = await _supabase
        .from('maintenance_reports')
        .update({
          'current_status': newStatus.value,
          if (newStatus == MaintenanceReportStatus.reopened)
            'resolved_at': null,
        })
        .eq('report_id', reportId)
        .eq('current_status', oldStatus.value)
        .select('report_id')
        .maybeSingle();

    if (updated == null) {
      throw Exception(
        'Report has changed. Please refresh',
      );
    }

    // Record report status history
    await _reportHistoryRepository.recordHistory(
      reportId: reportId,
      oldStatus: oldStatus,
      newStatus: newStatus,
      changedBy: adminId,
      note: transitionNote ?? 'Report officially closed',
    );

    // Notify Reporter
    await _notificationRepository.createNotification(
      userId: reporterId,
      reportId: reportId,
      title: notificationTitle,
      message: transitionNote == null
          ? notificationMessage
          : '$notificationMessage Note: $transitionNote',
    );
  }


  Future<void> rejectReport({
    required String reportId,
    required String reason,
  }) async {
    await _transitionReport(
      reportId: reportId,
      newStatus: MaintenanceReportStatus.rejected,
      note: reason,
    );
  }

  Future<void> cancelReport({
    required String reportId,
    required String reason,
  }) async {
    await _transitionReport(
      reportId: reportId,
      newStatus: MaintenanceReportStatus.cancelled,
      note: reason,
    );
  }

  Future<void> reopenReport({
    required String reportId,
    required String reason,
  }) async {
    await _transitionReport(
      reportId: reportId,
      newStatus: MaintenanceReportStatus.reopened,
      note: reason,
    );
  }

  Future<void> closeReport({
    required String reportId,
    String? note,
  }) async {
    await _transitionReport(
      reportId: reportId,
      newStatus: MaintenanceReportStatus.closed,
      note: note,
    );
  }

  Future<List<Map<String, dynamic>>> fetchAdminReports() async {
    await AuthHelper.requireAdmin();

    final response = await _supabase
        .from('maintenance_reports')  //join with fk and fetch from, not flat struct
        .select('''
        *,
        user_profiles(full_name),  
        locations(name, campus_id, campuses(campus_name)),
        assets(asset_name, asset_code),
        issue_categories(name)
      ''')
        .order('reported_at', ascending: false);
    final locations = await _supabase
        .from('locations')
        .select('location_id, parent_location_id, name');
    final locationMap = {
      for (final location in locations)
        location['location_id'] as String: location,
    };
    for (final report in response) {
      final names = <String>[];
      final visited = <String>{};
      String? id = report['location_id'] as String?;
      while (id != null && visited.add(id)) {
        final location = locationMap[id];
        if (location == null) break;
        names.insert(0, location['name'] as String);
        id = location['parent_location_id'] as String?;
      }
      report['location_path'] = names.join(' > ');
    }

    return response;
  }

}