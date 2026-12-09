import 'package:flutter/foundation.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/repositories/reporting_repository.dart';

// State management provider for the Reporter module (M1).
class ReportingProvider extends ChangeNotifier {
  final ReportingRepository _repository;

  ReportingProvider({ReportingRepository? repository})
      : _repository = repository ?? ReportingRepository();

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  List<IssueCategoryItem> _categories = [];
  List<LocationItem> _locations = [];
  List<AssetItem> _locationAssets = [];
  List<MaintenanceReport> _reports = [];
  List<ReportStatusHistoryItem> _reportHistory = [];

  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  List<IssueCategoryItem> get categories => _categories;
  List<LocationItem> get locations => _locations;
  List<AssetItem> get locationAssets => _locationAssets;
  List<MaintenanceReport> get reports => _reports;
  List<ReportStatusHistoryItem> get reportHistory => _reportHistory;

  int get pendingSyncCount =>
      _reports.where((r) => r.syncStatus != 'synced').length;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // Initial load: sync lookup tables and refresh reporter's report list.
  Future<void> initialize(String reporterId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.syncLookupData();
      _categories = await _repository.getIssueCategories();
      _locations = await _repository.getActiveLocations();
      _reports = await _repository.syncAndGetReports(reporterId);
    } catch (e) {
      _errorMessage = 'Failed to load reporting data: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Refresh reports and push any queued offline records.
  Future<void> refreshReports(String reporterId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _reports = await _repository.syncAndGetReports(reporterId);
    } catch (e) {
      _errorMessage = 'Failed to refresh reports: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Load assets belonging to the selected location in the submission form.
  Future<void> loadAssetsForLocation(String? locationId) async {
    if (locationId == null || locationId.isEmpty) {
      _locationAssets = [];
      notifyListeners();
      return;
    }

    _locationAssets = await _repository.getAssetsByLocation(locationId);
    notifyListeners();
  }

  // Submit a new maintenance report (offline-safe).
  Future<bool> submitReport({
    required String reporterId,
    required String locationId,
    String? assetId,
    required String issueCategoryId,
    required String title,
    required String description,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.submitReport(
        reporterId: reporterId,
        locationId: locationId,
        assetId: assetId,
        issueCategoryId: issueCategoryId,
        title: title,
        description: description,
      );
      _reports = await _repository.syncAndGetReports(reporterId);
      return true;
    } catch (e) {
      _errorMessage = 'Failed to submit report: $e';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  // Cancel a pending report.
  Future<bool> cancelReport({
    required MaintenanceReport report,
    required String userId,
    String? reason,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.transitionReportStatus(
        report: report,
        targetStatus: 'cancelled',
        userId: userId,
        note: reason,
      );
      _reports = await _repository.syncAndGetReports(userId);
      _reportHistory = await _repository.getReportStatusHistory(report.reportId);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  // Reopen a resolved report if the issue persists.
  Future<bool> reopenReport({
    required MaintenanceReport report,
    required String userId,
    String? reason,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.transitionReportStatus(
        report: report,
        targetStatus: 'reopened',
        userId: userId,
        note: reason,
      );
      _reports = await _repository.syncAndGetReports(userId);
      _reportHistory = await _repository.getReportStatusHistory(report.reportId);
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  // Load status history timeline for a report detail view.
  Future<void> loadReportHistory(String reportId) async {
    _reportHistory = await _repository.getReportStatusHistory(reportId);
    notifyListeners();
  }
}