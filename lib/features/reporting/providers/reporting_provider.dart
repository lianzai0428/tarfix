import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/repositories/reporting_repository.dart';

// State management for the Reporting module (M1): reports, drafts, history, and notifications.
class ReportingProvider extends ChangeNotifier {
  final ReportingRepository _repository;
  final Uuid _uuid;

  ReportingProvider({
    ReportingRepository? repository,
    Uuid? uuid,
  })  : _repository = repository ?? ReportingRepository(),
        _uuid = uuid ?? const Uuid();

  List<MaintenanceReport> _reports = [];
  List<IssueCategoryItem> _categories = [];
  List<LocationItem> _locations = [];
  List<AssetItem> _locationAssets = [];
  List<ReportStatusHistoryItem> _reportHistory = [];
  List<ReportDraft> _drafts = [];
  List<NotificationItem> _notifications = [];

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  List<MaintenanceReport> get reports => _reports;
  List<IssueCategoryItem> get categories => _categories;
  List<LocationItem> get locations => _locations;
  List<AssetItem> get locationAssets => _locationAssets;
  List<ReportStatusHistoryItem> get reportHistory => _reportHistory;
  List<ReportDraft> get drafts => _drafts;
  List<NotificationItem> get notifications => _notifications;

  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  int get pendingSyncCount =>
      _reports.where((r) => r.syncStatus != 'synced').length;

  int get draftCount => _drafts.length;

  int get unreadNotificationCount =>
      _notifications.where((n) => !n.isRead).length;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  // Initial load for a logged-in reporter.
  Future<void> initialize(String reporterId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.syncLookupData(userId: reporterId);
      _categories = await _repository.getIssueCategories(userId: reporterId);
      _locations = await _repository.getActiveLocations(userId: reporterId);
      _reports = await _repository.syncAndGetReports(reporterId);
      _drafts = await _repository.getDrafts(reporterId);
      _notifications = await _repository.syncAndGetNotifications(reporterId);
    } catch (e) {
      _errorMessage = 'Failed to load reporting data: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Push pending offline mutations and pull latest remote records.
  Future<void> refreshReports(String reporterId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.syncLookupData(userId: reporterId);
      _categories = await _repository.getIssueCategories(userId: reporterId);
      _locations = await _repository.getActiveLocations(userId: reporterId);
      _reports = await _repository.syncAndGetReports(reporterId);
      _drafts = await _repository.getDrafts(reporterId);
      _notifications = await _repository.syncAndGetNotifications(reporterId);
    } catch (e) {
      _errorMessage = 'Sync failed: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadAssetsForLocation(
      String? locationId, {
        String? userId,
      }) async {
    if (locationId == null || locationId.isEmpty) {
      _locationAssets = [];
      notifyListeners();
      return;
    }

    try {
      _locationAssets = await _repository.getAssetsByLocation(
        locationId,
        userId: userId,
      );
    } catch (e) {
      _locationAssets = [];
      _errorMessage = 'Failed to load location assets: $e';
    }
    notifyListeners();
  }

  // Returns the saved MaintenanceReport so the UI can inspect syncStatus strictly.
  Future<MaintenanceReport?> submitReport({
    required String reporterId,
    required String locationId,
    String? assetId,
    required String issueCategoryId,
    required String title,
    required String description,
    String? draftId,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final created = await _repository.submitReport(
        reporterId: reporterId,
        locationId: locationId,
        assetId: assetId,
        issueCategoryId: issueCategoryId,
        title: title,
        description: description,
      );

      if (draftId != null && draftId.isNotEmpty) {
        await _repository.deleteDraft(reporterId, draftId);
        _drafts = await _repository.getDrafts(reporterId);
      }

      _reports = await _repository.syncAndGetReports(reporterId);
      return created;
    } catch (e) {
      _errorMessage = 'Failed to submit report: $e';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<bool> cancelReport({
    required MaintenanceReport report,
    required String userId,
    String? reason,
  }) async {
    return _transitionStatus(
      report: report,
      targetStatus: 'cancelled',
      userId: userId,
      reason: reason,
    );
  }

  Future<bool> reopenReport({
    required MaintenanceReport report,
    required String userId,
    String? reason,
  }) async {
    return _transitionStatus(
      report: report,
      targetStatus: 'reopened',
      userId: userId,
      reason: reason,
    );
  }

  Future<bool> _transitionStatus({
    required MaintenanceReport report,
    required String targetStatus,
    required String userId,
    String? reason,
  }) async {
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _repository.transitionReportStatus(
        report: report,
        targetStatus: targetStatus,
        userId: userId,
        note: reason,
      );
      _reports = await _repository.syncAndGetReports(userId);
      _reportHistory = await _repository.getReportStatusHistory(
        report.reportId,
        userId: userId,
      );
      return true;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> loadReportHistory(String reportId, {String? userId}) async {
    try {
      _reportHistory = await _repository.getReportStatusHistory(
        reportId,
        userId: userId,
      );
    } catch (e) {
      _errorMessage = 'Failed to load status history: $e';
    }
    notifyListeners();
  }

  // --- Draft Management ---

  Future<void> loadDrafts(String userId) async {
    try {
      _drafts = await _repository.getDrafts(userId);
    } catch (e) {
      _errorMessage = 'Failed to load drafts: $e';
    }
    notifyListeners();
  }

  Future<ReportDraft?> saveDraft({
    String? draftId,
    required String userId,
    String? locationId,
    String? assetId,
    String? issueCategoryId,
    required String title,
    required String description,
  }) async {
    try {
      final draft = ReportDraft(
        draftId: (draftId != null && draftId.isNotEmpty)
            ? draftId
            : _uuid.v4(),
        userId: userId,
        locationId: locationId,
        assetId: assetId,
        issueCategoryId: issueCategoryId,
        title: title.trim(),
        description: description.trim(),
        updatedAt: DateTime.now().toUtc(),
      );
      await _repository.saveDraft(draft);
      _drafts = await _repository.getDrafts(userId);
      notifyListeners();
      return draft;
    } catch (e) {
      _errorMessage = 'Failed to save draft: $e';
      notifyListeners();
      return null;
    }
  }

  Future<void> deleteDraft(String userId, String draftId) async {
    try {
      await _repository.deleteDraft(userId, draftId);
      _drafts = await _repository.getDrafts(userId);
    } catch (e) {
      _errorMessage = 'Failed to delete draft: $e';
    }
    notifyListeners();
  }

  // --- Notifications ---

  Future<void> loadNotifications(String userId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _notifications = await _repository.syncAndGetNotifications(userId);
    } catch (e) {
      _errorMessage = 'Failed to load notifications: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> markNotificationAsRead(
      String userId,
      String notificationId,
      ) async {
    try {
      await _repository.markNotificationAsRead(userId, notificationId);
      _notifications = _notifications
          .map(
            (n) => n.notificationId == notificationId
            ? NotificationItem(
          notificationId: n.notificationId,
          userId: n.userId,
          reportId: n.reportId,
          workOrderId: n.workOrderId,
          title: n.title,
          message: n.message,
          isRead: true,
          createdAt: n.createdAt,
        )
            : n,
      )
          .toList();
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Failed to update notification: $e';
      notifyListeners();
    }
  }
}