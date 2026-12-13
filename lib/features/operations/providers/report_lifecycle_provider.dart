import 'package:flutter/foundation.dart';

import '../../../core/enums/maintenance_report_status.dart';
import '../../../core/enums/priority.dart';
import '../models/work_order.dart';
import '../repositories/report_lifecycle_repository.dart';

import '../../../core/models/report_status_history.dart';
import '../../../core/repositories/report_status_history_repository.dart';

class ReportLifecycleProvider extends ChangeNotifier {
  final _repository = ReportLifecycleRepository();
  final _historyRepository = ReportStatusHistoryRepository();


  List<Map<String, dynamic>> _reports = [];

  bool _isLoading = false;
  bool _isSaving = false;

  String? _error;

  bool _disposed = false;

  //filters and queries
  String _searchQuery = '';

  MaintenanceReportStatus? _statusFilter;
  Priority? _priorityFilter;

  String? _campusFilter;
  String? _categoryFilter;

  String _sortBy = 'newest';

  //GETTERS
  List<Map<String, dynamic>> get reports => List.unmodifiable(_reports);

  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;

  String? get error => _error;

  String get searchQuery => _searchQuery;

  MaintenanceReportStatus? get statusFilter => _statusFilter;

  Priority? get priorityFilter => _priorityFilter;

  String? get campusFilter => _campusFilter;
  String? get categoryFilter => _categoryFilter;

  String get sortBy => _sortBy;

  String reporterName(Map<String, dynamic> report) {
    return report['user_profiles']?['full_name']
    as String? ?? 'Unknown Reporter';
  }

  String locationName(Map<String, dynamic> report) {
    final path = report['location_path'] as String?;
    if (path != null && path.isNotEmpty) {
      return path;
    }
    return report['locations']?['name']
    as String? ?? '';
  }

  String? campusId(Map<String, dynamic> report) {
    return report['locations']?['campus_id'] as String?;
  }

  String campusName(Map<String, dynamic> report) {
    return report['locations']?['campuses']?['campus_name']
    as String? ?? '';
  }

  String assetName(Map<String, dynamic> report) {
    return report['assets']?['asset_name']
    as String? ?? '';
  }

  String issueCategory(Map<String, dynamic> report) {
    return report['issue_categories']?['name']
    as String? ?? '';
  }

  //SETTERS
  void setSearchQuery(String value) {
    _searchQuery = value;
    _notify();
  }

  void setStatusFilter(MaintenanceReportStatus? value) {
    _statusFilter = value;
    _notify();
  }

  void setPriorityFilter(Priority? value) {
    _priorityFilter = value;
    _notify();
  }

  void setCampusFilter(String? value) {
    _campusFilter = value;
    _notify();
  }

  void setCategoryFilter(String? value) {
    _categoryFilter = value;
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
    _campusFilter = null;
    _categoryFilter = null;
    _sortBy = 'newest';

    _notify();
  }

  List<Map<String, dynamic>> get filteredReports {
    final query = _searchQuery.trim().toLowerCase();

    final result = _reports.where((report) {
      final searchableText = [
        report['report_code'],
        report['title'],
        report['description'],
        reporterName(report),
        locationName(report),
        campusName(report),
        assetName(report),
        issueCategory(report),
      ].join(' ').toLowerCase();

      final matchesSearch =
          query.isEmpty || searchableText.contains(query);

      final matchesStatus =
          _statusFilter == null || report['current_status'] == _statusFilter!.value;

      final matchesPriority =
          _priorityFilter == null || report['priority'] == _priorityFilter!.name;

      final matchesCampus =
          _campusFilter == null || campusId(report) == _campusFilter;

      final matchesCategory =
          _categoryFilter == null || issueCategory(report) == _categoryFilter;

      return matchesSearch &&
          matchesStatus &&
          matchesPriority &&
          matchesCampus &&
          matchesCategory;

    }).toList();

    result.sort((a, b) {
      final aDate = DateTime.parse(a['reported_at']);
      final bDate = DateTime.parse(b['reported_at']);

      switch (_sortBy) {
        case 'oldest':
          return aDate.compareTo(bDate);

        case 'priority':
          final aPriority = a['priority'] == 'high' ? 2 : 1;
          final bPriority = b['priority'] == 'high' ? 2 : 1;

          final comparison =
          bPriority.compareTo(aPriority);

          if (comparison != 0) return comparison;

          return aDate.compareTo(bDate);

        default:
          return bDate.compareTo(aDate);
      }
    });

    return result;
  }

  Map<String, String> get campusOptions {
    final result = <String, String>{};

    for (final report in _reports) {
      final id = campusId(report);
      if (id != null) {
        result[id] = campusName(report);
      }
    }
    return result;
  }

  List<String> get categoryOptions {
    return _reports
        .map(issueCategory)
        .where((category) => category.isNotEmpty)
        .toSet()
        .toList()..sort();
  }

  int get totalCount => _reports.length;

  int countByStatus(MaintenanceReportStatus status) {
    return _reports.where((report) {
      return report['current_status'] == status.value;
    }).length;
  }

  int get pendingCount =>
      countByStatus(MaintenanceReportStatus.pending);

  int get inProgressCount =>
      countByStatus(MaintenanceReportStatus.inProgress);

  int get resolvedCount =>
      countByStatus(MaintenanceReportStatus.resolved);

  int get reopenedCount =>
      countByStatus(MaintenanceReportStatus.reopened);

  int get closedCount =>
      countByStatus(MaintenanceReportStatus.closed);

  int get unresolvedCount =>
      pendingCount + inProgressCount + reopenedCount;

  int get highPriorityCount {
    return _reports.where((report) {
      final status = report['current_status'];

      final unresolved =
          status == MaintenanceReportStatus.pending.value ||
              status == MaintenanceReportStatus.inProgress.value ||
              status == MaintenanceReportStatus.reopened.value;

      return unresolved && report['priority'] == 'high';
    }).length;
  }

  Future<List<ReportStatusHistory>> fetchHistory(
      String reportId,
  ) {
    return _historyRepository.fetchHistory(reportId);
  }

  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> loadReports() async {
    if (_isLoading || _isSaving || _disposed) return;

    _isLoading = true;
    _error = null;
    _notify();

    try {
      _reports = await _repository.fetchAdminReports();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Map<String, dynamic>? findReport(String reportId) {
    for (final report in _reports) {
      if (report['report_id'] == reportId) {
        return report;
      }
    }

    return null;
  }

  List<Map<String, dynamic>> reportsNeedingWorkOrder(
      List<WorkOrder> orders,
  ) {   // checking as report with or without workorder can still be pending
    final result = _reports.where((report) {
      final status = report['current_status'];

      final relatedOrders = orders.where((order) {
        return order.reportId == report['report_id'];
      });

      final hasActiveOrder = relatedOrders.any((order) => order.isActive);

      if (hasActiveOrder) return false;

      if (status == MaintenanceReportStatus.pending.value ||
          status == MaintenanceReportStatus.reopened.value) {
        return true;
      }

      if (status == MaintenanceReportStatus.inProgress.value) {
        return relatedOrders.any((order) {  //true if any cancelled
          return order.status.value == 'cancelled';
        });
      }

      return false;
    }).toList();

    result.sort((a, b) {
      return DateTime.parse(a['reported_at'])
          .compareTo(DateTime.parse(b['reported_at']));
    });

    return result;
  }

  Map<String, dynamic>? oldestReportNeedingWorkOrder(
      List<WorkOrder> orders,
      ) {
    final reports = reportsNeedingWorkOrder(orders);

    return reports.isEmpty ? null : reports.first;
  }

  Future<bool> _runAction(
      Future<void> Function() action,
  ) async {
    if (_isLoading || _isSaving || _disposed) {
      return false;
    }

    _isSaving = true;
    _error = null;
    _notify();

    try {
      await action();

      if (_disposed) return true;

      try {
        _reports = await _repository.fetchAdminReports();
      } catch (e) {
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

  Future<bool> rejectReport({
    required String reportId,
    required String reason,
  }) {
    return _runAction(
          () => _repository.rejectReport(
        reportId: reportId,
        reason: reason,
      ),
    );
  }

  Future<bool> cancelReport({
    required String reportId,
    required String reason,
  }) {
    return _runAction(
          () => _repository.cancelReport(
        reportId: reportId,
        reason: reason,
      ),
    );
  }

  Future<bool> reopenReport({
    required String reportId,
    required String reason,
  }) {
    return _runAction(
          () => _repository.reopenReport(
        reportId: reportId,
        reason: reason,
      ),
    );
  }

  Future<bool> closeReport({
    required String reportId,
    String? note,
  }) {
    return _runAction(
          () => _repository.closeReport(
        reportId: reportId,
        note: note,
      ),
    );
  }

}