import '../../../core/database/supabase_config.dart';

import '../../../core/enums/priority.dart';
import '../../../core/enums/work_order_status.dart';
import '../../../core/enums/maintenance_report_status.dart';
import '../../../core/enums/maintenance_event_status.dart';
import '../../../core/enums/maintenance_outcome.dart';

import '../../../core/repositories/notification_repository.dart';
import '../../../core/repositories/report_status_history_repository.dart';
import 'work_order_history_repository.dart';
import 'maintenance_record_repository.dart';

import '../models/work_order.dart';

import '../../../core/database/local_database.dart';

import '../../../core/utils/auth_helper.dart';
import '../../../core/utils/input_helper.dart';

class WorkOrderRepository {
  final _supabase = SupabaseConfig.client;
  final _historyRepository = WorkOrderHistoryRepository();
  final _notificationRepository = NotificationRepository();
  final _reportHistoryRepository = ReportStatusHistoryRepository();
  final _maintenanceRecordRepository = MaintenanceRecordRepository();
  final _localDatabase = LocalDatabase();

  //helper method assuming maximum work order num is 99999
  Future<String> _generateWorkOrderCode() async {
    final response = await _supabase
        .from('work_orders')
        .select('work_order_code')
        .like('work_order_code', 'WO-%')
        .order('work_order_code', ascending: false)
        .limit(1)
        .maybeSingle();

    int nextNumber = 1;

    if (response != null) {
      final code = response['work_order_code'] as String;

      final currentNumber = int.parse(
        code.substring(3),
      );

      nextNumber = currentNumber + 1;
    }

    if (nextNumber > 99999) {  //assume limit for our assignment scope
      throw Exception('WorkOrder code limit reached');
    }

    return 'WO-${nextNumber.toString().padLeft(5, '0')}';
  }

  //helper method for validation
  Future<String> _requireEligibleTechnician(
      String technicianId,
      ) async {
    final technician = await _supabase
        .from('technicians')
        .select('user_id, is_active')
        .eq('technician_id', technicianId)
        .maybeSingle();

    if (technician == null) {
      throw Exception('Technician not found');
    }

    if (technician['is_active'] != true) {
      throw Exception('Technician is inactive');
    }

    final userId = technician['user_id'] as String;

    final profile = await _supabase
        .from('user_profiles')
        .select('app_role')
        .eq('user_id', userId)
        .maybeSingle();

    if (profile == null ||
        profile['app_role'] != 'technician') {
      throw Exception('Invalid technician account');
    }

    return userId; //notification link to userid not technicianid
  }

  //helper method for validating current technician session for WO
  Future<String> _requireAssignedTechnician(
      WorkOrder order,
  ) async {
    final userId = await AuthHelper.requireTechnician();

    final technician = await _supabase
        .from('technicians')
        .select('technician_id, is_active')
        .eq('user_id', userId)
        .maybeSingle();

    if (technician == null) {
      throw Exception('Technician record not found');
    }

    if (technician['is_active'] != true) {
      throw Exception('Technician is inactive');
    }

    if (technician['technician_id'] !=
        order.technicianId) {
      throw Exception(
        'This WorkOrder is not assigned to you',
      );
    }

    return userId;
  }

  void _validatePriorityDeadline({
    required Priority priority,
    required DateTime? dueAt,
    bool deadlineChanged = true,
  }) {
    if (priority == Priority.high && dueAt == null) {
      throw Exception(
        'Deadline is required for high-priority WorkOrders',
      );
    }

    if (deadlineChanged &&
        dueAt != null &&
        !dueAt.isAfter(DateTime.now())) {
      throw Exception(
        'Deadline must be in the future',
      );
    }
  }

  Future<List<WorkOrder>> fetchWorkOrders() async {
    final response = await _supabase
        .from('work_orders')
        .select()
        .order('created_at', ascending: false);

    return response
        .map((json) => WorkOrder.fromJson(json))
        .toList();
  }

  Future<WorkOrder?> fetchWorkOrderById(
      String workOrderId,
      ) async {
    final response = await _supabase
        .from('work_orders')
        .select()
        .eq('work_order_id', workOrderId)
        .maybeSingle();

    if (response == null) {
      return null;
    }

    return WorkOrder.fromJson(response);
  }

  Future<List<WorkOrder>> fetchTechnicianWorkOrders(
      String technicianId,
      ) async {
    final response = await _supabase
        .from('work_orders')
        .select()
        .eq('technician_id', technicianId)
        .order('created_at', ascending: false);

    return response
        .map((json) => WorkOrder.fromJson(json))
        .toList();
  }

  Future<List<WorkOrder>> fetchSourceWorkOrders({
    String? reportId,
    String? eventId,
  }) async {
    if ((reportId == null) == (eventId == null)) { //cannot coexist
      throw Exception('Exactly one source is required');
    }

    final response = await _supabase
        .from('work_orders')
        .select()
        .eq(
      reportId != null ? 'report_id' : 'event_id',
      reportId ?? eventId!,
    )
        .order('created_at', ascending: false);

    return response
        .map((json) => WorkOrder.fromJson(json))
        .toList();
  }

  Future<String> createWorkOrder({
    String? reportId,
    String? eventId,
    required String instructions,
    Priority priority = Priority.normal,
    DateTime? dueAt,
  }) async {
    final adminId = await AuthHelper.requireAdmin();

    if ((reportId == null) == (eventId == null)) {
      throw Exception('Exactly one source is required');
    }

    if (instructions.trim().isEmpty) {
      throw Exception('Instructions are required');
    }

    final now = DateTime.now();

    final existingOrders = await fetchSourceWorkOrders(
      reportId: reportId,
      eventId: eventId,
    );

    if (existingOrders.any((order) => order.isActive)) {
      throw Exception(
        'Source already has an active WorkOrder',
      );
    }

    // Validate MaintenanceReport source
    if (reportId != null) {
      final report = await _supabase
          .from('maintenance_reports')
          .select('current_status')
          .eq('report_id', reportId)
          .maybeSingle();

      if (report == null) {
        throw Exception('Maintenance report not found');
      }

      final status = MaintenanceReportStatus.fromString(
        report['current_status'] as String,
      );

      if (status != MaintenanceReportStatus.pending &&
          status != MaintenanceReportStatus.reopened &&
          status != MaintenanceReportStatus.inProgress) {
        throw Exception(
          'Invalid report status for WorkOrder creation',
        );
      }

      if (status == MaintenanceReportStatus.inProgress &&
          !existingOrders.any(
                (order) =>
            order.status == WorkOrderStatus.cancelled,
          )) {
        throw Exception(
          'No cancelled WorkOrder to replace',
        );
      }
    }

    // Validate MaintenanceEvent source
    if (eventId != null) {
      final event = await _supabase
          .from('maintenance_events')
          .select('status, end_at')
          .eq('event_id', eventId)
          .maybeSingle();

      if (event == null) {
        throw Exception('Maintenance event not found');
      }

      final status = MaintenanceEventStatus.values.byName(
        event['status'] as String,
      );

      final endAt = DateTime.parse(
        event['end_at'] as String,
      );

      if ((status != MaintenanceEventStatus.scheduled &&
          status != MaintenanceEventStatus.ongoing) ||
          !endAt.isAfter(now)) {
        throw Exception(
          'Event is not eligible for maintenance',
        );
      }

      dueAt = endAt;
    }

    _validatePriorityDeadline(
      priority: priority,
      dueAt: dueAt,
    );

    // Generate WorkOrder code
    final workOrderCode =
    await _generateWorkOrderCode();

    // Create WorkOrder
    final response = await _supabase
        .from('work_orders')
        .insert({
          'work_order_code': workOrderCode,
          'report_id': reportId,
          'event_id': eventId,
          'instructions': instructions.trim(),
          'priority': priority.name,
          'due_at': dueAt?.toUtc().toIso8601String(), // convert back to timestamptz
          'created_by': adminId,
          'status': WorkOrderStatus.pending.value,
        })
        .select('work_order_id')
        .single();

    final workOrderId =
    response['work_order_id'] as String;

    // Synchronize report priority
    if (reportId != null) {
      await _supabase
          .from('maintenance_reports')
          .update({
            'priority': priority.name,
          })
          .eq('report_id', reportId)
          .select('report_id')
          .single();
    }

    // Record initial WorkOrder history
    await _historyRepository.recordHistory(
      workOrderId: workOrderId,
      oldStatus: null,
      newStatus: WorkOrderStatus.pending,
      changedBy: adminId,
      note: 'WorkOrder created',
    );

    return workOrderId;
  }

  Future<void> assignTechnician({
    required String workOrderId,
    required String technicianId,
  }) async {
    final adminId = await AuthHelper.requireAdmin();

    final order = await fetchWorkOrderById(workOrderId);

    if (order == null) {
      throw Exception('WorkOrder not found');
    }

    if (order.status != WorkOrderStatus.pending ||
        order.technicianId != null) {
      throw Exception(
        'WorkOrder must be pending and unassigned',
      );
    }

    final technicianUserId = await _requireEligibleTechnician(technicianId);

    final updated = await _supabase
        .from('work_orders')
        .update({
          'technician_id': technicianId,
          'status': WorkOrderStatus.assigned.value,
        })
        .eq('work_order_id', workOrderId)
        .eq('status', WorkOrderStatus.pending.value)
        .isFilter('technician_id', null)
        .select('work_order_id')
        .maybeSingle();

    if (updated == null) {
      throw Exception(
        'WorkOrder has changed. Please refresh and try again',
      );
    }

    await _historyRepository.recordHistory(
      workOrderId: workOrderId,
      oldStatus: order.status,
      newStatus: WorkOrderStatus.assigned,
      changedBy: adminId,
      note: 'Technician assigned to WorkOrder',
    );

    await _notificationRepository.createNotification(
      userId: technicianUserId,
      reportId: order.reportId,
      workOrderId: workOrderId,
      title: 'New maintenance assignment',
      message:
      'You have been assigned to ${order.workOrderCode}',
    );
  }

  Future<void> reassignTechnician({
    required String workOrderId,
    required String technicianId,
    required String reason,
  }) async {
    final adminId = await AuthHelper.requireAdmin();

    if (reason.trim().isEmpty) {
      throw Exception('Reassignment reason is required');
    }

    final order = await fetchWorkOrderById(workOrderId);

    if (order == null) {
      throw Exception('WorkOrder not found');
    }

    if (order.status != WorkOrderStatus.assigned &&
        order.status != WorkOrderStatus.inProgress) {
      throw Exception(
        'WorkOrder cannot be reassigned in its current status',
      );
    }

    final oldTechnicianId = order.technicianId;

    if (oldTechnicianId == null) {
      throw Exception('WorkOrder has no assigned technician');
    }

    if (oldTechnicianId == technicianId) {
      throw Exception('Technician is already assigned');
    }

    final oldTechnician = await _supabase
        .from('technicians')
        .select('user_id')
        .eq('technician_id', oldTechnicianId)
        .single();

    final oldUserId = oldTechnician['user_id'] as String;

    final newUserId = await _requireEligibleTechnician(technicianId);

    final updated = await _supabase
        .from('work_orders')
        .update({
          'technician_id': technicianId,
          'status': WorkOrderStatus.assigned.value,
        })
        .eq('work_order_id', workOrderId)
        .eq('status', order.status.value)
        .eq('technician_id', oldTechnicianId)
        .select('work_order_id')
        .maybeSingle();

    if (updated == null) {
      throw Exception(
        'WorkOrder has changed. Please refresh and try again',
      );
    }

    await _historyRepository.recordHistory(
      workOrderId: workOrderId,
      oldStatus: order.status,
      newStatus: WorkOrderStatus.assigned,
      changedBy: adminId,
      note: reason.trim(),
      oldTechnicianId: oldTechnicianId,
      newTechnicianId: technicianId,
    );

    await _notificationRepository.createNotification(
      userId: oldUserId,
      reportId: order.reportId,
      workOrderId: workOrderId,
      title: 'WorkOrder reassigned',
      message:
      '${order.workOrderCode} has been reassigned '
          'to another technician.',
    );

    await _notificationRepository.createNotification(
      userId: newUserId,
      reportId: order.reportId,
      workOrderId: workOrderId,
      title: 'New reassigned WorkOrder',
      message:
      '${order.workOrderCode} has been assigned to you.',
    );
  }

  Future<void> startWorkOrder(
      String workOrderId,
  ) async {
    final order = await fetchWorkOrderById(workOrderId);

    if (order == null) {
      throw Exception('WorkOrder not found');
    }

    final userId = await _requireAssignedTechnician(order);
    if (order.status != WorkOrderStatus.assigned) {
      throw Exception(
        'Only assigned WorkOrders can be started',
      );
    }

    if (order.eventId != null) {
      final event = await _supabase
          .from('maintenance_events')
          .select('start_at, end_at, status')
          .eq('event_id', order.eventId!)
          .single();
      final startAt = DateTime.parse(
        event['start_at'] as String,
      );
      final endAt = DateTime.parse(
        event['end_at'] as String,
      );
      final currentTime = DateTime.now();
      if (event['status'] == 'cancelled') {
        throw Exception('Maintenance event has been cancelled');
      }
      if (currentTime.isBefore(startAt)) {
        throw Exception(
          'Maintenance cannot start before the scheduled event begins',
        );
      }
      if (!currentTime.isBefore(endAt) &&
          order.startedAt == null) {
        throw Exception(
          'The scheduled maintenance period has ended',
        );
      }
    }

    final reportId = order.reportId;

    String? reporterId;
    MaintenanceReportStatus? oldReportStatus;

    // Validate associated MaintenanceReport
    if (reportId != null) {
      final report = await _supabase
          .from('maintenance_reports')
          .select('reporter_id, current_status')
          .eq('report_id', reportId)
          .maybeSingle();

      if (report == null) {
        throw Exception('Maintenance report not found');
      }

      reporterId = report['reporter_id'] as String;
      oldReportStatus = MaintenanceReportStatus.fromString(
                          report['current_status'] as String,
                        );

      if (oldReportStatus != MaintenanceReportStatus.pending &&
          oldReportStatus != MaintenanceReportStatus.reopened &&
          oldReportStatus != MaintenanceReportStatus.inProgress) {
        throw Exception(
          'Report is not eligible for maintenance',
        );
      }
    }

    final now = DateTime.now().toUtc().toIso8601String();

    // Update WorkOrder
    final updated = await _supabase
        .from('work_orders')
        .update({
          'status': WorkOrderStatus.inProgress.value,
          if (order.startedAt == null)
            'started_at': now,
        })
        .eq('work_order_id', workOrderId)
        .eq('status', WorkOrderStatus.assigned.value)
        .eq('technician_id', order.technicianId!)
        .select('work_order_id')
        .maybeSingle();

    if (updated == null) {
      throw Exception(
        'WorkOrder has changed. Please refresh',
      );
    }

    // Record WorkOrder history
    await _historyRepository.recordHistory(
      workOrderId: workOrderId,
      oldStatus: WorkOrderStatus.assigned,
      newStatus: WorkOrderStatus.inProgress,
      changedBy: userId,
      note: 'Technician started maintenance',
    );

    // Synchronize MaintenanceReport
    if (reportId != null && oldReportStatus != null &&
        oldReportStatus != MaintenanceReportStatus.inProgress) {
      final updatedReport = await _supabase
          .from('maintenance_reports')
          .update({
            'current_status':
            MaintenanceReportStatus.inProgress.value,
          })
          .eq('report_id', reportId)
          .eq('current_status', oldReportStatus.value)
          .select('report_id')
          .maybeSingle();

      if (updatedReport == null) {
        throw Exception(
          'Unable to synchronize report status',
        );
      }

      // Record report status history
      await _reportHistoryRepository.recordHistory(
        reportId: reportId,
        oldStatus: oldReportStatus,
        newStatus: MaintenanceReportStatus.inProgress,
        changedBy: userId,
        note: 'Maintenance work has started',
      );

      // Notify Reporter
      await _notificationRepository.createNotification(
        userId: reporterId!,
        reportId: reportId,
        workOrderId: workOrderId,
        title: 'Maintenance in progress',
        message:
        'Maintenance work for your report '
            'has started.',
      );
    }
  }

  Future<String> submitMaintenanceRecord({
    required String workOrderId,
    required String findings,
    String? faultCause,
    required String actionTaken,
    required MaintenanceOutcome outcome,
    String? evidencePath,
  }) async {
    final order = await fetchWorkOrderById(workOrderId);

    if (order == null) {
      throw Exception('WorkOrder not found');
    }

    final userId = await _requireAssignedTechnician(order);

    if (order.status != WorkOrderStatus.inProgress) {
      throw Exception(
        'Only in-progress WorkOrders can be submitted',
      );
    }

    if (findings.trim().isEmpty) {
      throw Exception('Findings are required');
    }

    if (actionTaken.trim().isEmpty) {
      throw Exception('Action taken is required');
    }

    // Create MaintenanceRecord
    final recordId = await _maintenanceRecordRepository.createRecord(
      workOrderId: workOrderId,
      technicianId: order.technicianId!,
      findings: findings,
      faultCause: faultCause,
      actionTaken: actionTaken,
      outcome: outcome,
      evidencePath: evidencePath,
    );

    // Update WorkOrder status
    final updated = await _supabase
        .from('work_orders')
        .update({'status': WorkOrderStatus.awaitingVerification.value,})
        .eq('work_order_id', workOrderId)
        .eq('status', WorkOrderStatus.inProgress.value)
        .eq('technician_id', order.technicianId!)
        .select('work_order_id')
        .maybeSingle();

    if (updated == null) {
      throw Exception(
        'WorkOrder has changed. Please refresh',
      );
    }

    // Record WorkOrder history
    await _historyRepository.recordHistory(
      workOrderId: workOrderId,
      oldStatus: WorkOrderStatus.inProgress,
      newStatus: WorkOrderStatus.awaitingVerification,
      changedBy: userId,
      note: 'Maintenance submitted: ${outcome.value}',
    );

    // Notify Admin
    await _notificationRepository.createNotification(
      userId: order.createdBy,
      reportId: order.reportId,
      workOrderId: workOrderId,
      title: 'Maintenance awaiting verification',
      message:
      '${order.workOrderCode} has been submitted '
          'for verification.',
    );

    return recordId;
  }

  Future<void> verifyWorkOrder({
    required String workOrderId,
    required bool approved,
    String? note,
  }) async {
    final adminId = await AuthHelper.requireAdmin();

    final order = await fetchWorkOrderById(workOrderId);

    if (order == null) {
      throw Exception('WorkOrder not found');
    }

    if (order.status !=
        WorkOrderStatus.awaitingVerification) {
      throw Exception(
        'WorkOrder is not awaiting verification',
      );
    }

    final verificationNote = InputHelper.nullIfEmpty(note);

    if (!approved && verificationNote == null) {
      throw Exception(
        'Reason is required when returning maintenance',
      );
    }

    // Retrieve latest MaintenanceRecord
    final record = await _maintenanceRecordRepository
        .fetchLatestRecord(workOrderId);

    if (record == null) {
      throw Exception('MaintenanceRecord not found');
    }

    if (approved && record.outcome != MaintenanceOutcome.completed) {
      throw Exception(
        'Only completed maintenance can be accepted',
      );
    }

    // Validate assigned Technician
    final technicianId = order.technicianId;
    if (technicianId == null) {
      throw Exception('Assigned technician not found');
    }
    if (record.technicianId != technicianId) {
      throw Exception(
        'Latest maintenance record does not belong '
            'to the assigned technician',
      );
    }

    final technician = await _supabase
        .from('technicians')
        .select('user_id')
        .eq('technician_id', technicianId)
        .single();

    final technicianUserId = technician['user_id'] as String;

    // Validate associated MaintenanceReport
    final reportId = order.reportId;

    String? reporterId;

    if (reportId != null) {
      final report = await _supabase
          .from('maintenance_reports')
          .select('reporter_id, current_status')
          .eq('report_id', reportId)
          .maybeSingle();

      if (report == null) {
        throw Exception('Maintenance report not found');
      }

      if (report['current_status'] !=
          MaintenanceReportStatus.inProgress.value) {
        throw Exception(
          'Report is not in progress',
        );
      }

      reporterId = report['reporter_id'] as String;
    }

    // Determine verification result
    final newStatus = approved
        ? WorkOrderStatus.closed
        : WorkOrderStatus.inProgress;

    final now = DateTime.now().toUtc().toIso8601String();

    // Update WorkOrder
    final updated = await _supabase
        .from('work_orders')
        .update({
          'status': newStatus.value,
          if (approved) 'completed_at': now,
        })
        .eq('work_order_id', workOrderId)
        .eq(
          'status',
          WorkOrderStatus.awaitingVerification.value,
        )
        .eq('technician_id', technicianId)
        .select('work_order_id')
        .maybeSingle();

    if (updated == null) {
      throw Exception(
        'WorkOrder has changed. Please refresh',
      );
    }

    // Record WorkOrder history
    await _historyRepository.recordHistory(
      workOrderId: workOrderId,
      oldStatus: WorkOrderStatus.awaitingVerification,
      newStatus: newStatus,
      changedBy: adminId,
      note: verificationNote ??
          'Maintenance verified and accepted',
    );

    // Resolve associated report if accepted
    if (approved && reportId != null) {
      final updatedReport = await _supabase
          .from('maintenance_reports')
          .update({
            'current_status':
            MaintenanceReportStatus.resolved.value,
            'resolved_at': now,
          })
          .eq('report_id', reportId)
          .eq(
            'current_status',
            MaintenanceReportStatus.inProgress.value,
          )
          .select('report_id')
          .maybeSingle();

      if (updatedReport == null) {
        throw Exception(
          'Unable to resolve maintenance report',
        );
      }

      await _reportHistoryRepository.recordHistory(
        reportId: reportId,
        oldStatus: MaintenanceReportStatus.inProgress,
        newStatus: MaintenanceReportStatus.resolved,
        changedBy: adminId,
        note: 'Maintenance verified by administrator',
      );

      // Notify Reporter
      await _notificationRepository.createNotification(
        userId: reporterId!,
        reportId: reportId,
        workOrderId: workOrderId,
        title: 'Maintenance report resolved',
        message:
        'Maintenance work for your report '
            'has been completed and verified.',
      );
    }

    // Notify Technician
    await _notificationRepository.createNotification(
      userId: technicianUserId,
      reportId: reportId,
      workOrderId: workOrderId,
      title: approved
          ? 'Maintenance verified'
          : 'Maintenance returned',
      message: approved
          ? '${order.workOrderCode} has been verified '
          'and closed.'
          : '${order.workOrderCode} requires further '
          'maintenance. Reason: $verificationNote',
    );
  }

  Future<void> cancelWorkOrder({
    required String workOrderId,
    required String reason,
  }) async {
    final adminId = await AuthHelper.requireAdmin();

    if (reason.trim().isEmpty) {
      throw Exception('Cancellation reason is required');
    }

    final order = await fetchWorkOrderById(workOrderId);

    if (order == null) {
      throw Exception('WorkOrder not found');
    }

    if (!order.isActive) {
      throw Exception(
        'Only active WorkOrders can be cancelled',
      );
    }

    final technicianId = order.technicianId;

    String? technicianUserId;

    // Retrieve assigned Technician's user ID
    if (technicianId != null) {
      final technician = await _supabase
          .from('technicians')
          .select('user_id')
          .eq('technician_id', technicianId)
          .single();

      technicianUserId = technician['user_id'] as String;
    }

    // Prepare WorkOrder update instruction but not execute yet
    final query = _supabase
        .from('work_orders')
        .update({
          'status': WorkOrderStatus.cancelled.value,
        })
        .eq('work_order_id', workOrderId)
        .eq('status', order.status.value);

    // Ensure assignment has not changed
    final updated = await (  //await executes
        technicianId == null
            ? query.isFilter('technician_id', null)
            : query.eq('technician_id', technicianId)
        )
        .select('work_order_id')
        .maybeSingle();

    if (updated == null) {
      throw Exception(
        'WorkOrder has changed. Please refresh',
      );
    }

    // Record cancellation history
    await _historyRepository.recordHistory(
      workOrderId: workOrderId,
      oldStatus: order.status,
      newStatus: WorkOrderStatus.cancelled,
      changedBy: adminId,
      note: reason.trim(),
    );

    // Notify assigned Technician, if applicable
    if (technicianUserId != null) {
      await _notificationRepository.createNotification(
        userId: technicianUserId,
        reportId: order.reportId,
        workOrderId: workOrderId,
        title: 'WorkOrder cancelled',
        message:
        '${order.workOrderCode} has been cancelled. '
            'Reason: ${reason.trim()}',
      );
    }
  }

  Future<void> updateWorkOrderDetails({
    required String workOrderId,
    required Priority priority,
    required DateTime? dueAt,
  }) async {
    await AuthHelper.requireAdmin();

    final order = await fetchWorkOrderById(workOrderId);

    if (order == null) {
      throw Exception('WorkOrder not found');
    }

    if (!order.isActive) {
      throw Exception(
        'Only active WorkOrders can be modified',
      );
    }
    if (order.eventId != null) {
      final event = await _supabase
          .from('maintenance_events')
          .select('end_at')
          .eq('event_id', order.eventId!)
          .single();

      dueAt = DateTime.parse(event['end_at'] as String);
    }
    // Determine whether priority has changed
    final priorityChanged = order.priority != priority;

    // Determine whether deadline has changed
    final deadlineChanged = order.dueAt == null
        ? dueAt != null
        : dueAt == null || !order.dueAt!.isAtSameMomentAs(dueAt);

    // Validate priority and deadline
    _validatePriorityDeadline(
      priority: priority,
      dueAt: dueAt,
      deadlineChanged: order.eventId == null && deadlineChanged,
    );

    // No changes required
    if (!priorityChanged && !deadlineChanged) {
      return;
    }

    // Retrieve assigned Technician's user ID
    String? technicianUserId;

    if (order.technicianId != null) {
      final technician = await _supabase
          .from('technicians')
          .select('user_id')
          .eq('technician_id', order.technicianId!)
          .single();

      technicianUserId = technician['user_id'] as String;
    }

    // Prepare WorkOrder update
    var query = _supabase
        .from('work_orders')
        .update({
          'priority': priority.name,
          'due_at': dueAt?.toUtc().toIso8601String(),
        })
        .eq('work_order_id', workOrderId)
        .eq('status', order.status.value)
        .eq('priority', order.priority.name);

    // Check whether original deadline has changed
    query = order.dueAt == null
        ? query.isFilter('due_at', null)
        : query.eq(
            'due_at',
            order.dueAt!.toUtc().toIso8601String(),
          );

    // Check whether Technician assignment has changed
    query = order.technicianId == null
        ? query.isFilter('technician_id', null)
        : query.eq('technician_id', order.technicianId!);

    final updated = await query
        .select('work_order_id')
        .maybeSingle();

    if (updated == null) {
      throw Exception(
        'WorkOrder has changed. Please refresh',
      );
    }

    // Synchronize MaintenanceReport priority
    if (priorityChanged && order.reportId != null) {
      await _supabase
          .from('maintenance_reports')
          .update({
            'priority': priority.name,
          })
          .eq('report_id', order.reportId!)
          .select('report_id')
          .single();
    }

    // Notify assigned Technician
    if (technicianUserId != null) {
      final changes = <String>[];

      if (priorityChanged) {
        changes.add(
          'Priority changed from ${order.priority.name} to ${priority.name}.',
        );
      }

      if (deadlineChanged) {
        changes.add(
          dueAt == null
              ? 'Deadline has been removed.'
              : 'Deadline has been updated.',
        );
      }

      await _notificationRepository.createNotification(
        userId: technicianUserId,
        reportId: order.reportId,
        workOrderId: workOrderId,
        title: 'WorkOrder details updated',
        message: '${order.workOrderCode}: ${changes.join(' ')}',
      );
    }
  }

  //sqllite functions
  //save workorders into sqllite
  Future<void> _cacheWorkOrders({
    required String userId,
    required List<WorkOrder> orders,
  }) async {
    final db = await _localDatabase.database;

    final cachedAt = DateTime.now().toUtc().toIso8601String();

    await db.transaction((txn) async {
      // Remove previous cached WorkOrders
      await txn.delete(
        'cached_work_orders',
        where: 'user_id = ?',
        whereArgs: [userId],
      );

      // Insert latest WorkOrders
      for (final order in orders) {
        await txn.insert(
          'cached_work_orders',
          {
            'user_id': userId,
            'work_order_id': order.workOrderId,
            'work_order_code': order.workOrderCode,
            'report_id': order.reportId,
            'event_id': order.eventId,
            'instructions': order.instructions,
            'priority': order.priority.name,
            'technician_id': order.technicianId,
            'status': order.status.value,
            'due_at': order.dueAt?.toUtc().toIso8601String(),
            'created_by': order.createdBy,
            'created_at': order.createdAt.toUtc().toIso8601String(),
            'started_at': order.startedAt?.toUtc().toIso8601String(),
            'completed_at': order.completedAt?.toUtc().toIso8601String(),
            'cached_at': cachedAt,
          },
        );
      }
    });
  }

  Future<List<WorkOrder>> fetchCachedWorkOrders() async {
    final userId = _supabase.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('Please log in first');
    }

    final db = await _localDatabase.database;

    final rows = await db.query(
      'cached_work_orders',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );

    return rows
        .map((row) => WorkOrder.fromJson(row))
        .toList();
  }

  Future<List<WorkOrder>> refreshMyWorkOrders() async {
    final userId = await AuthHelper.requireTechnician();

    // Retrieve Technician ID
    final technician = await _supabase  //dont use fetchTechnicianByUserId()
        .from('technicians')
        .select('technician_id, is_active')
        .eq('user_id', userId)
        .maybeSingle();

    if (technician == null) {
      throw Exception('Technician record not found');
    }

    if (technician['is_active'] != true) {
      throw Exception('Technician is inactive');
    }

    final technicianId = technician['technician_id'] as String;

    // Reuse existing remote retrieval
    final orders = await fetchTechnicianWorkOrders(technicianId);

    // Ensure the account has not changed
    if (_supabase.auth.currentUser?.id != userId) {
      throw Exception('User session has changed');
    }
    // Save latest WorkOrders into SQLite
    await _cacheWorkOrders(
      userId: userId,
      orders: orders,
    );
    return orders;
  }

  Future<Map<String, Map<String, dynamic>>>
  fetchWorkOrderSourceDetails(
      List<WorkOrder> orders,
  ) async {
    if (orders.isEmpty) return {};

    final response = await _supabase
        .from('work_orders')
        .select('''
        work_order_id,
        maintenance_reports(
          report_code,
          title,
          location_id,
          locations(name, campus_id, campuses(campus_name))
        ),
        maintenance_events(
          title,
          location_id,
          locations(name, campus_id, campuses(campus_name)),
          start_at,
          end_at
        )
      ''')
        .inFilter(
      'work_order_id',
      orders.map((order) => order.workOrderId).toList(),
    );
    final locations = await _supabase
        .from('locations')
        .select('location_id, parent_location_id, name');
    final locationMap = {
      for (final location in locations)
        location['location_id'] as String: location,
    };
    for (final row in response) {
      final source = (row['maintenance_reports'] ??
          row['maintenance_events']) as Map<String, dynamic>?;
      if (source == null) continue;
      final names = <String>[];
      final visited = <String>{};
      String? id = source['location_id'] as String?;
      while (id != null && visited.add(id)) {
        final location = locationMap[id];
        if (location == null) break;
        names.insert(0, location['name'] as String);
        id = location['parent_location_id'] as String?;
      }
      source['location_path'] = names.join(' > ');
    }

    return {
      for (final row in response)
        row['work_order_id'] as String: row,
    };
  }

}