import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/repositories/reporting_repository.dart';
import 'package:tarfix/features/reporting/widgets/reporting_ui.dart';
import 'package:tarfix/features/resources/repositories/location_repository.dart';

// Helper container holding resolved Building -> Floor -> Room IDs for a location.
class ResolvedLocationHierarchy {
  final String? buildingId;
  final String? floorId;
  final String? roomId;


  const ResolvedLocationHierarchy({
    this.buildingId,
    this.floorId,
    this.roomId,
  });
}

// State management for the Reporting module (M1): reports, drafts, hierarchy, assets, notifications, and campus updates.
class ReportingProvider extends ChangeNotifier {
  final ReportingRepository _repository;
  final Uuid _uuid;

  bool _disposed = false;

  Future<void> refreshRealtime(String userId) async {
    if (_disposed || _isLoading || _isSubmitting) return;

    _isLoading = true;

    try {
      _reports = await _repository.syncAndGetReports(
        userId,
        pushPending: false,
      );

      _notifications =
      await _repository.syncAndGetNotifications(userId);

      _announcements =
      await _repository.syncAndGetAnnouncements(userId);

      _maintenanceEvents =
      await _repository.syncAndGetMaintenanceEvents(userId);

    } catch (e) {
      _errorMessage = 'Realtime refresh failed: $e';
    } finally {
      _isLoading = false;

      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  ReportingProvider({
    ReportingRepository? repository,
    Uuid? uuid,
  })  : _repository = repository ?? ReportingRepository(),
        _uuid = uuid ?? const Uuid() {
    ReportingAccessibility.instance.addListener(_onAccessibilityChanged);
  }

  void _onAccessibilityChanged() {
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ReportingAccessibility.instance.removeListener(_onAccessibilityChanged);
    super.dispose();
  }

  List<MaintenanceReport> _reports = [];
  List<IssueCategoryItem> _categories = [];
  List<LocationItem> _locations = [];
  List<AssetItem> _allAssets = [];
  List<AssetItem> _locationAssets = [];
  List<ReportStatusHistoryItem> _reportHistory = [];
  List<ReportDraft> _drafts = [];
  List<NotificationItem> _notifications = [];
  List<AnnouncementItem> _announcements = [];
  List<MaintenanceEventItem> _maintenanceEvents = [];
  Map<String, String> _campusNames = {};

  final Map<String, bool> _workOrderLockCache = {};
  bool _isCheckingWorkOrder = false;

  bool _isLoading = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  List<MaintenanceReport> get reports => _reports;
  List<IssueCategoryItem> get categories => _categories;
  List<LocationItem> get locations => _locations;
  List<AssetItem> get allAssets => _allAssets;
  List<AssetItem> get locationAssets => _locationAssets;
  List<ReportStatusHistoryItem> get reportHistory => _reportHistory;
  List<ReportDraft> get drafts => _drafts;
  List<NotificationItem> get notifications => _notifications;
  List<AnnouncementItem> get announcements => _announcements;
  List<MaintenanceEventItem> get maintenanceEvents => _maintenanceEvents;

  List<MaintenanceEventItem> get activeEvents => _maintenanceEvents
      .where((e) =>
  e.status.toLowerCase() == 'ongoing' ||
      e.status.toLowerCase() == 'scheduled')
      .toList();
  String campusName(String campusId) {
    return _campusNames[campusId] ?? 'Campus $campusId';
  }
  bool get isLoading => _isLoading;
  bool get isSubmitting => _isSubmitting;
  bool get isCheckingWorkOrder => _isCheckingWorkOrder;
  String? get errorMessage => _errorMessage;

  int get pendingSyncCount =>
      _reports.where((r) => r.syncStatus != 'synced').length;

  int get draftCount => _drafts.length;

  int get unreadNotificationCount =>
      _notifications.where((n) => !n.isRead).length;

  bool hasWorkOrderLock(String reportId) =>
      _workOrderLockCache[reportId] ?? false;

  Future<void> _loadCampusNames() async {
    try {
      final campuses = await LocationRepository().getCampuses();

      _campusNames = {
        for (final c in campuses) c.id: c.name,
      };
    } catch (_) {
      // Retain existing campus names if loading fails.
    }
  }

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
      await ReportingAccessibility.instance.load();
      await _repository.syncLookupData(userId: reporterId);
      _categories = await _repository.getIssueCategories(userId: reporterId);
      _locations = await _repository.getActiveLocations(userId: reporterId);
      await _loadCampusNames();
      _allAssets = await _repository.getAllActiveAssets(userId: reporterId);
      _reports = await _repository.syncAndGetReports(
        reporterId,
        onConflict: (reportId, message) {
          _errorMessage = message;
        },
      );
      _drafts = await _repository.getDrafts(reporterId);
      _notifications = await _repository.syncAndGetNotifications(reporterId);
      _announcements = await _repository.syncAndGetAnnouncements(reporterId);
      _maintenanceEvents =
      await _repository.syncAndGetMaintenanceEvents(reporterId);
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
      await _loadCampusNames();
      _allAssets = await _repository.getAllActiveAssets(userId: reporterId);
      _reports = await _repository.syncAndGetReports(
        reporterId,
        onConflict: (reportId, message) {
          _errorMessage = message;
        },
      );
      _drafts = await _repository.getDrafts(reporterId);
      _notifications = await _repository.syncAndGetNotifications(reporterId);
      _announcements = await _repository.syncAndGetAnnouncements(reporterId);
      _maintenanceEvents =
      await _repository.syncAndGetMaintenanceEvents(reporterId);
    } catch (e) {
      _errorMessage = 'Sync failed: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Refresh campus announcements and scheduled maintenance events only.
  Future<void> loadCampusUpdates(String userId) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _announcements = await _repository.syncAndGetAnnouncements(userId);
      _maintenanceEvents =
      await _repository.syncAndGetMaintenanceEvents(userId);
    } catch (e) {
      _errorMessage = 'Failed to load campus updates: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  MaintenanceEventItem? findEventById(String? eventId) {
    if (eventId == null || eventId.isEmpty) return null;
    for (final event in _maintenanceEvents) {
      if (event.eventId == eventId) return event;
    }
    return null;
  }

  // --- Hierarchical Location Helpers (Building -> Floor -> Room) ---

  List<LocationItem> getBuildingLocations() {
    final buildings = _locations
        .where((l) => l.locationType.toLowerCase() == 'building')
        .toList();
    if (buildings.isNotEmpty) return buildings;

    final roots = _locations
        .where(
            (l) => l.parentLocationId == null || l.parentLocationId!.isEmpty)
        .toList();
    return roots.isNotEmpty ? roots : List<LocationItem>.from(_locations);
  }

  List<LocationItem> getFloorLocations(String buildingId) {
    return _locations
        .where((l) =>
    l.parentLocationId == buildingId &&
        l.locationType.toLowerCase() == 'floor')
        .toList();
  }

  List<LocationItem> getRoomLocations(String parentId) {
    return _locations
        .where((l) =>
    l.parentLocationId == parentId &&
        l.locationType.toLowerCase() == 'room')
        .toList();
  }

  List<LocationItem> getChildLocations(String parentId) {
    return _locations.where((l) => l.parentLocationId == parentId).toList();
  }

  LocationItem? findLocationById(String? locationId) {
    if (locationId == null || locationId.isEmpty) return null;
    for (final loc in _locations) {
      if (loc.locationId == locationId) return loc;
    }
    return null;
  }

  // Build human-readable spatial path (e.g., "Block A > Floor 1 > Room B101").
  String resolveLocationPath(String? locationId, {String? fallbackName}) {
    if (locationId == null || locationId.isEmpty) {
      return fallbackName ?? 'Location recorded';
    }

    final chain = _buildAncestorChain(locationId);
    if (chain.isEmpty) {
      return fallbackName ?? locationId;
    }
    return chain.map((l) => l.name).join(' > ');
  }

  // Resolve any leaf or intermediate locationId back into Building / Floor / Room dropdown IDs.
  ResolvedLocationHierarchy resolveLocationHierarchy(String? locationId) {
    if (locationId == null || locationId.isEmpty) {
      return const ResolvedLocationHierarchy();
    }

    final chain = _buildAncestorChain(locationId);
    if (chain.isEmpty) {
      return const ResolvedLocationHierarchy();
    }

    if (chain.length == 1) {
      return ResolvedLocationHierarchy(buildingId: chain.first.locationId);
    }

    String? buildingId;
    String? floorId;
    String? roomId;

    for (final loc in chain) {
      final type = loc.locationType.toLowerCase();
      if (type == 'building') {
        buildingId = loc.locationId;
      } else if (type == 'floor') {
        floorId = loc.locationId;
      } else if (type == 'room') {
        roomId = loc.locationId;
      }
    }

    buildingId ??= chain.first.locationId;
    return ResolvedLocationHierarchy(
      buildingId: buildingId,
      floorId: floorId,
      roomId: roomId,
    );
  }

  List<LocationItem> _buildAncestorChain(String locationId) {
    final chain = <LocationItem>[];
    final visited = <String>{};
    LocationItem? current = findLocationById(locationId);

    while (current != null && !visited.contains(current.locationId)) {
      visited.add(current.locationId);
      chain.insert(0, current);
      current = findLocationById(current.parentLocationId);
    }

    return chain;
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

  // Check if a pending report is locked by an existing WorkOrder.
  Future<void> checkWorkOrderLock(MaintenanceReport report) async {
    if (report.currentStatus != 'pending') {
      _workOrderLockCache[report.reportId] = false;
      notifyListeners();
      return;
    }

    _isCheckingWorkOrder = true;
    notifyListeners();

    try {
      final hasLock = await _repository.hasWorkOrderForReport(
        report.reportId,
        syncStatus: report.syncStatus,
      );
      _workOrderLockCache[report.reportId] = hasLock;
    } finally {
      _isCheckingWorkOrder = false;
      notifyListeners();
    }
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
      return _reports.firstWhere(
            (r) => r.reportId == created.reportId,
        orElse: () => created,
      );
    } catch (e) {
      _errorMessage = 'Failed to submit report: $e';
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  // Edit an existing pending report before any WorkOrder is created.
  Future<MaintenanceReport?> updatePendingReport({
    required MaintenanceReport existingReport,
    required String userId,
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
      final updated = await _repository.updatePendingReport(
        existingReport: existingReport,
        userId: userId,
        locationId: locationId,
        assetId: assetId,
        issueCategoryId: issueCategoryId,
        title: title,
        description: description,
      );

      bool rejected = false;

      _reports = await _repository.syncAndGetReports(
        userId,
        onConflict: (reportId, message) {
          _errorMessage = message;

          if (reportId == existingReport.reportId) {
            rejected = true;
          }
        },
      );

      if (rejected) return null;

      return _reports.firstWhere(
            (r) => r.reportId == updated.reportId,
        orElse: () => updated,
      );
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Bad state: ', '');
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
      bool rejected = false;
      _reports = await _repository.syncAndGetReports(
        userId,
        onConflict: (reportId, message) {
          _errorMessage = message;

          if (reportId == report.reportId) {
            rejected = true;
          }
        },
      );
      _reportHistory = await _repository.getReportStatusHistory(
        report.reportId,
        userId: userId,
      );
      return !rejected;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Bad state: ', '');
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