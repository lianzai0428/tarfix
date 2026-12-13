import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../core/enums/priority.dart';
import '../../../core/enums/work_order_status.dart';
import '../../../core/enums/maintenance_outcome.dart';
import '../models/work_order.dart';
import '../repositories/work_order_repository.dart';

import '../models/work_order_history.dart';
import '../repositories/work_order_history_repository.dart';

class WorkOrderProvider extends ChangeNotifier {
  final _repository = WorkOrderRepository();
  final _historyRepository = WorkOrderHistoryRepository();

  final bool isTechnician;

  WorkOrderProvider({required this.isTechnician});

  List<WorkOrder> _orders = [];
  Map<String, Map<String, dynamic>> _sourceDetails = {};

  bool _isLoading = false;
  bool _isSaving = false;
  bool _isUsingCache = false;
  bool _disposed = false;

  String? _error;
  String? _sourceWarning;

  String _searchQuery = '';
  WorkOrderStatus? _statusFilter;
  Priority? _priorityFilter;
  String? _technicianFilter;
  String? _campusFilter;
  bool? _reportBasedFilter;
  bool _overdueOnly = false;
  String _sortBy = 'newest';

  // GETTERS

  List<WorkOrder> get orders => List.unmodifiable(_orders);

  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get isUsingCache => _isUsingCache;

  String? get error => _error;
  String? get sourceWarning => _sourceWarning;

  String get searchQuery => _searchQuery;
  WorkOrderStatus? get statusFilter => _statusFilter;
  Priority? get priorityFilter => _priorityFilter;
  String? get technicianFilter => _technicianFilter;
  String? get campusFilter => _campusFilter;
  bool? get reportBasedFilter => _reportBasedFilter;
  bool get overdueOnly => _overdueOnly;
  String get sortBy => _sortBy;

  // SOURCE INFORMATION

  Map<String, dynamic>? _sourceOf(WorkOrder order) {
    return _sourceDetails[order.workOrderId]?[
    order.reportId != null
        ? 'maintenance_reports'
        : 'maintenance_events'
    ] as Map<String, dynamic>?;
  }

  DateTime? sourceEventStartAt(WorkOrder order) {
    if (order.eventId == null) return null;

    return DateTime.tryParse(
      _sourceOf(order)?['start_at'] as String? ?? '',
    );
  }

  DateTime? sourceEventEndAt(WorkOrder order) {
    if (order.eventId == null) return null;

    return DateTime.tryParse(
      _sourceOf(order)?['end_at'] as String? ?? '',
    );
  }

  String sourceTitle(WorkOrder order) =>
      _sourceOf(order)?['title'] as String? ?? order.instructions;

  String? sourceReportCode(WorkOrder order) =>
      _sourceOf(order)?['report_code'] as String?;

  String? sourceLocationName(WorkOrder order) {
    final source = _sourceOf(order);
    final path = source?['location_path'] as String?;
    if (path != null && path.isNotEmpty) {
      return path;
    }
    return source?['locations']?['name'] as String?;
  }

  String? sourceCampusId(WorkOrder order) =>
      _sourceOf(order)?['locations']?['campus_id'] as String?;

  String? sourceCampusName(WorkOrder order) =>
      _sourceOf(order)?['locations']?['campuses']?['campus_name']
      as String?;

  Map<String, String> get campusOptions {
    final result = <String, String>{};

    for (final order in _orders) {
      final id = sourceCampusId(order);
      final name = sourceCampusName(order);

      if (id != null && name != null) {
        result[id] = name;
      }
    }
    return result;
  }

  // SEARCHING, FILTERING AND SORTING

  List<WorkOrder> get filteredOrders {
    final query = _searchQuery.trim().toLowerCase();

    final result = _orders.where((order) {
      final text = [
        order.workOrderCode,
        order.instructions,
        sourceTitle(order),
        sourceReportCode(order) ?? '',
        sourceLocationName(order) ?? '',
        sourceCampusName(order) ?? '',
      ].join(' ').toLowerCase();

      return text.contains(query) &&
          (_statusFilter == null ||
              order.status == _statusFilter) &&
          (_priorityFilter == null ||
              order.priority == _priorityFilter) &&
          (_technicianFilter == null ||
              order.technicianId == _technicianFilter) &&
          (_campusFilter == null ||
              sourceCampusId(order) == _campusFilter) &&
          (_reportBasedFilter == null ||
              (order.reportId != null) == _reportBasedFilter) &&
          (!_overdueOnly || order.isOverdue);
    }).toList();

    switch (_sortBy) {
      case 'oldest':
        result.sort((a, b) => a.createdAt.compareTo(b.createdAt));
        break;

      case 'priority':
        result.sort((a, b) {
          final comparison =
          b.priority.index.compareTo(a.priority.index);

          return comparison != 0
              ? comparison
              : b.createdAt.compareTo(a.createdAt);
        });
        break;

      case 'deadline':
        result.sort((a, b) {
          if (a.dueAt == null && b.dueAt == null) return 0;
          if (a.dueAt == null) return 1;
          if (b.dueAt == null) return -1;

          return a.dueAt!.compareTo(b.dueAt!);
        });
        break;

      default:
        result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }

    return result;
  }

  // FILTER SETTERS

  void setSearchQuery(String value) {
    _searchQuery = value;
    _notify();
  }

  void setStatusFilter(WorkOrderStatus? value) {
    _statusFilter = value;
    _notify();
  }

  void setPriorityFilter(Priority? value) {
    _priorityFilter = value;
    _notify();
  }

  void setTechnicianFilter(String? value) {
    _technicianFilter = value;
    _notify();
  }

  void setCampusFilter(String? value) {
    _campusFilter = value;
    _notify();
  }

  void setReportBasedFilter(bool? value) {
    _reportBasedFilter = value;
    _notify();
  }

  void setOverdueOnly(bool value) {
    _overdueOnly = value;
    _notify();
  }

  void setSortBy(String value) {
    _sortBy = value;
    _notify();
  }

  void resetFilters() {
    _searchQuery = '';
    _statusFilter = null;
    _priorityFilter = null;
    _technicianFilter = null;
    _campusFilter = null;
    _reportBasedFilter = null;
    _overdueOnly = false;
    _sortBy = 'newest';

    _notify();
  }

  // DASHBOARD STATISTICS

  int get totalCount => _orders.length;

  int countByStatus(WorkOrderStatus status) =>
      _orders.where((o) => o.status == status).length;

  int get activeCount =>
      _orders.where((o) => o.isActive).length;

  int get overdueCount =>
      _orders.where((o) => o.isOverdue).length;

  int get highPriorityCount =>
      _orders.where((o) =>
      o.isActive && o.priority == Priority.high).length;

  int get awaitingVerificationCount =>
      countByStatus(WorkOrderStatus.awaitingVerification);

  int get closedCount =>
      countByStatus(WorkOrderStatus.closed);

  WorkOrder? findWorkOrder(String workOrderId) {
    for (final order in _orders) {
      if (order.workOrderId == workOrderId) return order;
    }
    return null;
  }

  // DATA RETRIEVAL

  Future<void> _retrieveOrders({bool allowCache = true}) async {
    List<WorkOrder> result;
    bool usingCache = false;

    if (isTechnician) {
      try {
        result = await _repository.refreshMyWorkOrders();
      } catch (e) {
        if (!allowCache ||
            _disposed ||
            (e is! SocketException && e is! TimeoutException)) {
          rethrow;
        }

        result = await _repository.fetchCachedWorkOrders();
        usingCache = true;
      }
    } else {
      result = await _repository.fetchWorkOrders();
    }

    if (_disposed) return;

    Map<String, Map<String, dynamic>> details = {};
    String? warning;

    if (!usingCache) {
      try {
        details = await _repository.fetchWorkOrderSourceDetails(result);
      } catch (e) {
        warning = 'Unable to retrieve related source details: $e';
      }
    }

    if (_disposed) return;

    _orders = result;
    _isUsingCache = usingCache;
    _sourceDetails = details;
    _sourceWarning = warning;
  }

  Future<void> loadWorkOrders() async {
    if (_isLoading || _isSaving || _disposed) return;

    _isLoading = true;
    _error = null;
    _notify();

    try {
      await _retrieveOrders();
    } catch (e) {
      _orders = [];
      _isUsingCache = false;
      _error = e.toString();
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<List<WorkOrderHistory>> fetchHistory(
      String workOrderId,
  ) {
    return _historyRepository.fetchHistory(workOrderId);
  }

  // COMMON DATABASE ACTION HANDLER

  Future<bool> _runAction(Future<void> Function() action) async {
    if (_isSaving || _isLoading || _disposed) return false;

    if (_isUsingCache) {
      _error = 'Connect to the internet to perform this action';
      _notify();
      return false;
    }

    _isSaving = true;
    _error = null;
    _notify();

    try {
      await action();

      if (_disposed) return true;

      try {
        await _retrieveOrders(allowCache: false);
      } catch (e) {
        _orders = [];
        _isUsingCache = false;
        _error = 'Operation succeeded, but refresh failed: $e';
      }

      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isSaving = false;
      _notify();
    }
  }

  // WORKORDER OPERATIONS

  Future<bool> createWorkOrder({
    String? reportId,
    String? eventId,
    required String instructions,
    Priority priority = Priority.normal,
    DateTime? dueAt,
  }) =>
      _runAction(() async {
        await _repository.createWorkOrder(
          reportId: reportId,
          eventId: eventId,
          instructions: instructions,
          priority: priority,
          dueAt: dueAt,
        );
      });

  Future<bool> assignTechnician({
    required String workOrderId,
    required String technicianId,
  }) =>
      _runAction(() => _repository.assignTechnician(
        workOrderId: workOrderId,
        technicianId: technicianId,
      ));

  Future<bool> reassignTechnician({
    required String workOrderId,
    required String technicianId,
    required String reason,
  }) =>
      _runAction(() => _repository.reassignTechnician(
        workOrderId: workOrderId,
        technicianId: technicianId,
        reason: reason,
      ));

  Future<bool> startWorkOrder(String workOrderId) =>
      _runAction(() => _repository.startWorkOrder(workOrderId));

  Future<bool> verifyWorkOrder({
    required String workOrderId,
    required bool approved,
    String? note,
  }) =>
      _runAction(() => _repository.verifyWorkOrder(
        workOrderId: workOrderId,
        approved: approved,
        note: note,
      ));

  Future<bool> cancelWorkOrder({
    required String workOrderId,
    required String reason,
  }) =>
      _runAction(() => _repository.cancelWorkOrder(
        workOrderId: workOrderId,
        reason: reason,
      ));

  Future<bool> updateWorkOrderDetails({
    required String workOrderId,
    required Priority priority,
    required DateTime? dueAt,
  }) =>
      _runAction(() => _repository.updateWorkOrderDetails(
        workOrderId: workOrderId,
        priority: priority,
        dueAt: dueAt,
      ));

  Future<bool> submitMaintenanceRecord({
    required String workOrderId,
    required String findings,
    String? faultCause,
    required String actionTaken,
    required MaintenanceOutcome outcome,
    String? evidencePath,
  }) =>
      _runAction(() async {
        await _repository.submitMaintenanceRecord(
          workOrderId: workOrderId,
          findings: findings,
          faultCause: faultCause,
          actionTaken: actionTaken,
          outcome: outcome,
          evidencePath: evidencePath,
        );
      });

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}