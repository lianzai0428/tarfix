import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:tarfix/core/database/supabase_config.dart';
import 'package:tarfix/features/reporting/db/reporting_database.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';

// Coordinates offline-first SQLite caching and Supabase synchronization for M1.
class ReportingRepository {
  final ReportingDatabase _localDb;
  final SupabaseClient _supabase;
  final Uuid _uuid;

  ReportingRepository({
    ReportingDatabase? localDb,
    SupabaseClient? supabase,
    Uuid? uuid,
  })  : _localDb = localDb ?? ReportingDatabase.instance,
        _supabase = supabase ?? SupabaseConfig.client,
        _uuid = uuid ?? const Uuid();

  // Refresh lookup tables from Supabase and fall back to SQLite cache if offline.
  Future<void> syncLookupData() async {
    try {
      final categoriesRaw = await _supabase
          .from('issue_categories')
          .select('issue_category_id, name, description')
          .order('name', ascending: true);

      final locationsRaw = await _supabase
          .from('locations')
          .select('location_id, campus_id, parent_location_id, name, location_type, status')
          .eq('status', 'active')
          .order('name', ascending: true);

      final assetsRaw = await _supabase
          .from('assets')
          .select(
          'asset_id, asset_code, asset_name, asset_category_id, location_id, condition, lifecycle_status, is_deleted')
          .eq('is_deleted', false)
          .order('asset_name', ascending: true);

      final categories = (categoriesRaw as List)
          .map((e) => IssueCategoryItem.fromMap(Map<String, dynamic>.from(e)))
          .toList();
      final locations = (locationsRaw as List)
          .map((e) => LocationItem.fromMap(Map<String, dynamic>.from(e)))
          .toList();
      final assets = (assetsRaw as List)
          .map((e) => AssetItem.fromMap(Map<String, dynamic>.from(e)))
          .toList();

      await _localDb.cacheLookupData(
        categories: categories,
        locations: locations,
        assets: assets,
      );
    } catch (_) {
      // Keep existing local SQLite lookup cache when network is unavailable.
    }
  }

  Future<List<IssueCategoryItem>> getIssueCategories() {
    return _localDb.getCachedIssueCategories();
  }

  Future<List<LocationItem>> getActiveLocations() {
    return _localDb.getCachedLocations();
  }

  Future<List<AssetItem>> getAssetsByLocation(String locationId) {
    return _localDb.getCachedAssetsByLocation(locationId);
  }

  // Generate a unique human-readable report code (e.g., RPT-20261209-A1B2).
  String _generateReportCode(DateTime now) {
    final datePart = DateFormat('yyyyMMdd').format(now.toUtc());
    final suffix = _uuid.v4().substring(0, 4).toUpperCase();
    return 'RPT-$datePart-$suffix';
  }

  // Save report to SQLite immediately and attempt remote sync to Supabase.
  Future<MaintenanceReport> submitReport({
    required String reporterId,
    required String locationId,
    String? assetId,
    required String issueCategoryId,
    required String title,
    required String description,
  }) async {
    final now = DateTime.now().toUtc();
    final reportId = _uuid.v4();
    final reportCode = _generateReportCode(now);

    final draftReport = MaintenanceReport(
      reportId: reportId,
      reportCode: reportCode,
      reporterId: reporterId,
      locationId: locationId,
      assetId: assetId,
      issueCategoryId: issueCategoryId,
      title: title.trim(),
      description: description.trim(),
      priority: 'normal',
      currentStatus: 'pending',
      reportedAt: now,
      syncStatus: 'pending_create',
    );

    // 1. Persist locally first for offline resilience.
    await _localDb.upsertReport(draftReport);

    // 2. Attempt immediate upload to Supabase.
    try {
      await _supabase
          .from('maintenance_reports')
          .insert(draftReport.toSupabaseInsertMap());
      await _localDb.markReportAsSynced(reportId);
    } catch (_) {
      // Remain in 'pending_create' state until next online sync.
    }

    final allReports = await _localDb.getReportsByReporter(reporterId);
    return allReports.firstWhere(
          (r) => r.reportId == reportId,
      orElse: () => draftReport,
    );
  }

  // Push pending local mutations and pull latest remote reports into SQLite.
  Future<List<MaintenanceReport>> syncAndGetReports(String reporterId) async {
    await _pushUnsyncedReports(reporterId);

    try {
      final remoteRaw = await _supabase
          .from('maintenance_reports')
          .select()
          .eq('reporter_id', reporterId)
          .order('reported_at', ascending: false);

      final remoteReports = (remoteRaw as List)
          .map((e) => MaintenanceReport.fromMap(
        Map<String, dynamic>.from(e),
        defaultSyncStatus: 'synced',
      ))
          .toList();

      await _localDb.upsertSyncedReports(remoteReports);
    } catch (_) {
      // Fall back to local SQLite records when offline.
    }

    return _localDb.getReportsByReporter(reporterId);
  }

  // Upload queued offline creations and status updates to Supabase.
  Future<void> _pushUnsyncedReports(String reporterId) async {
    final pendingList = await _localDb.getUnsyncedReports(reporterId);

    for (final report in pendingList) {
      try {
        if (report.syncStatus == 'pending_create') {
          await _supabase
              .from('maintenance_reports')
              .insert(report.toSupabaseInsertMap());
          await _localDb.markReportAsSynced(report.reportId);
        } else if (report.syncStatus == 'pending_update') {
          await _supabase
              .from('maintenance_reports')
              .update({'current_status': report.currentStatus})
              .eq('report_id', report.reportId);

          final localHistory = await _localDb.getLocalHistory(report.reportId);
          for (final entry in localHistory) {
            if (entry.newStatus == 'cancelled' ||
                entry.newStatus == 'reopened') {
              await _supabase
                  .from('report_status_history')
                  .upsert(entry.toMap(), ignoreDuplicates: true);
            }
          }

          await _localDb.markReportAsSynced(report.reportId);
        }
      } catch (_) {
        // Keep unsynced status and retry on the next sync cycle.
      }
    }
  }

  // Cancel a 'pending' report or reopen a 'resolved' report.
  Future<void> transitionReportStatus({
    required MaintenanceReport report,
    required String targetStatus, // 'cancelled' or 'reopened'
    required String userId,
    String? note,
  }) async {
    if (targetStatus == 'cancelled' && report.currentStatus != 'pending') {
      throw StateError('Only pending reports can be cancelled.');
    }
    if (targetStatus == 'reopened' && report.currentStatus != 'resolved') {
      throw StateError('Only resolved reports can be reopened.');
    }

    final historyItem = ReportStatusHistoryItem(
      historyId: _uuid.v4(),
      reportId: report.reportId,
      oldStatus: report.currentStatus,
      newStatus: targetStatus,
      changedBy: userId,
      note: (note != null && note.trim().isNotEmpty) ? note.trim() : null,
      changedAt: DateTime.now().toUtc(),
    );

    // 1. Update local SQLite state and audit log first.
    await _localDb.updateLocalReportStatus(
      reportId: report.reportId,
      newStatus: targetStatus,
      syncStatus: 'pending_update',
    );
    await _localDb.insertLocalHistory(historyItem);

    // 2. Attempt immediate synchronization with Supabase.
    try {
      await _supabase
          .from('maintenance_reports')
          .update({'current_status': targetStatus})
          .eq('report_id', report.reportId);

      await _supabase
          .from('report_status_history')
          .insert(historyItem.toMap());

      await _localDb.markReportAsSynced(report.reportId);
    } catch (_) {
      // Remain queued as 'pending_update' for automatic retry later.
    }
  }

  // Fetch reporter-facing status timeline for a specific report.
  Future<List<ReportStatusHistoryItem>> getReportStatusHistory(
      String reportId,
      ) async {
    try {
      final remoteRaw = await _supabase
          .from('report_status_history')
          .select()
          .eq('report_id', reportId)
          .order('changed_at', ascending: true);

      final items = (remoteRaw as List)
          .map((e) => ReportStatusHistoryItem.fromMap(Map<String, dynamic>.from(e)))
          .toList();

      await _localDb.replaceReportHistory(reportId, items);
      return items;
    } catch (_) {
      return _localDb.getLocalHistory(reportId);
    }
  }
}