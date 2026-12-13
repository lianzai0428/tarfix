import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:tarfix/core/database/local_database.dart';
import 'package:tarfix/core/database/supabase_config.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';

// Coordinates offline-first SQLite caching (shared LocalDatabase) and Supabase sync for M1.
class ReportingRepository {
  final SupabaseClient _supabase;
  final Uuid _uuid;

  ReportingRepository({
    SupabaseClient? supabase,
    Uuid? uuid,
  })  : _supabase = supabase ?? SupabaseConfig.client,
        _uuid = uuid ?? const Uuid();

  String _resolveUserId(String? userId) {
    if (userId != null && userId.isNotEmpty) return userId;
    return _supabase.auth.currentUser?.id ?? '';
  }

  // Refresh lookup tables from Supabase and fall back to per-user SQLite cache if offline.
  Future<void> syncLookupData({String? userId}) async {
    final uid = _resolveUserId(userId);
    if (uid.isEmpty) return;

    try {
      final categoriesRaw = await _supabase
          .from('issue_categories')
          .select('issue_category_id, name, description')
          .order('name', ascending: true);

      final locationsRaw = await _supabase
          .from('locations')
          .select(
          'location_id, campus_id, parent_location_id, name, location_type, status')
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

      final db = await LocalDatabase().database;
      await db.transaction((txn) async {
        await txn.delete(
          'cached_issue_categories',
          where: 'user_id = ?',
          whereArgs: [uid],
        );
        for (final item in categories) {
          await txn.insert(
            'cached_issue_categories',
            {...item.toMap(), 'user_id': uid},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }

        await txn.delete(
          'cached_locations',
          where: 'user_id = ?',
          whereArgs: [uid],
        );
        for (final item in locations) {
          await txn.insert(
            'cached_locations',
            {...item.toMap(), 'user_id': uid},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }

        await txn.delete(
          'cached_assets',
          where: 'user_id = ?',
          whereArgs: [uid],
        );
        for (final item in assets) {
          await txn.insert(
            'cached_assets',
            {...item.toSqliteMap(), 'user_id': uid},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      });
    } catch (_) {
      // Keep existing local SQLite lookup cache when network is unavailable.
    }
  }

  Future<List<IssueCategoryItem>> getIssueCategories({String? userId}) async {
    final uid = _resolveUserId(userId);
    final db = await LocalDatabase().database;
    final rows = await db.query(
      'cached_issue_categories',
      where: 'user_id = ?',
      whereArgs: [uid],
      orderBy: 'name ASC',
    );
    return rows.map(IssueCategoryItem.fromMap).toList();
  }

  Future<List<LocationItem>> getActiveLocations({String? userId}) async {
    final uid = _resolveUserId(userId);
    final db = await LocalDatabase().database;
    final rows = await db.query(
      'cached_locations',
      where: 'user_id = ? AND status = ?',
      whereArgs: [uid, 'active'],
      orderBy: 'name ASC',
    );
    return rows.map(LocationItem.fromMap).toList();
  }

  Future<List<AssetItem>> getAssetsByLocation(
      String locationId, {
        String? userId,
      }) async {
    final uid = _resolveUserId(userId);
    final db = await LocalDatabase().database;
    final rows = await db.query(
      'cached_assets',
      where: 'user_id = ? AND location_id = ? AND is_deleted = 0',
      whereArgs: [uid, locationId],
      orderBy: 'asset_name ASC',
    );
    return rows.map(AssetItem.fromMap).toList();
  }

  // Retrieve all non-deleted cached assets for global browsing and search.
  Future<List<AssetItem>> getAllActiveAssets({String? userId}) async {
    final uid = _resolveUserId(userId);
    final db = await LocalDatabase().database;
    final rows = await db.query(
      'cached_assets',
      where: 'user_id = ? AND is_deleted = 0',
      whereArgs: [uid],
      orderBy: 'asset_name ASC',
    );
    return rows.map(AssetItem.fromMap).toList();
  }

  // Check whether any WorkOrder already exists for a report.
  // Unsynced local creations cannot have remote WorkOrders yet.
  Future<bool> hasWorkOrderForReport(
      String reportId, {
        String? syncStatus,
      }) async {
    if (syncStatus == 'pending_create') return false;

    try {
      final rows = await _supabase
          .from('work_orders')
          .select('work_order_id')
          .eq('report_id', reportId)
          .limit(1);
      return (rows as List).isNotEmpty;
    } catch (_) {
      // Allow local flow when offline; remote sync will re-verify when online.
      return false;
    }
  }

  // Generate a unique human-readable report code (e.g., RPT-20261210-A1B2).
  String _generateReportCode(DateTime now) {
    final datePart = DateFormat('yyyyMMdd').format(now.toUtc());
    final suffix = _uuid.v4().substring(0, 4).toUpperCase();
    return 'RPT-$datePart-$suffix';
  }

  Future<List<MaintenanceReport>> _getLocalReportsByUser(String userId) async {
    final db = await LocalDatabase().database;
    final rows = await db.rawQuery('''
      SELECT
        r.*,
        l.name AS location_name,
        a.asset_name AS asset_name,
        c.name AS category_name
      FROM cached_reports r
      LEFT JOIN cached_locations l
        ON r.location_id = l.location_id AND l.user_id = r.user_id
      LEFT JOIN cached_assets a
        ON r.asset_id = a.asset_id AND a.user_id = r.user_id
      LEFT JOIN cached_issue_categories c
        ON r.issue_category_id = c.issue_category_id AND c.user_id = r.user_id
      WHERE r.user_id = ?
      ORDER BY r.reported_at DESC
    ''', [userId]);

    return rows.map(MaintenanceReport.fromMap).toList();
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

    final db = await LocalDatabase().database;

    // 1. Persist locally first for offline resilience.
    final initialHistory = ReportStatusHistoryItem(
      historyId: reportId,
      reportId: reportId,
      oldStatus: null,
      newStatus: 'pending',
      changedBy: reporterId,
      note: 'Report submitted',
      changedAt: now,
    );
    await db.transaction((txn) async {
      await txn.insert(
        'cached_reports',
        {...draftReport.toSqliteMap(), 'user_id': reporterId},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.insert(
        'cached_report_history',
        {...initialHistory.toMap(), 'user_id': reporterId},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });

    final allReports = await _getLocalReportsByUser(reporterId);
    return allReports.firstWhere(
          (r) => r.reportId == reportId,
      orElse: () => draftReport,
    );
  }

  // Edit an existing report only while it is pending and has no WorkOrder.
  Future<MaintenanceReport> updatePendingReport({
    required MaintenanceReport existingReport,
    required String userId,
    required String locationId,
    String? assetId,
    required String issueCategoryId,
    required String title,
    required String description,
  }) async {
    if (existingReport.currentStatus != 'pending') {
      throw StateError('Only pending reports can be edited.');
    }

    final hasWorkOrder = await hasWorkOrderForReport(
      existingReport.reportId,
      syncStatus: existingReport.syncStatus,
    );
    if (hasWorkOrder) {
      throw StateError(
        'This report cannot be edited because a WorkOrder has already been created.',
      );
    }

    final isPendingCreate = existingReport.syncStatus == 'pending_create';
    final nextLocalSyncStatus =
    isPendingCreate ? 'pending_create' : 'pending_update';

    final updatedReport = MaintenanceReport(
      reportId: existingReport.reportId,
      reportCode: existingReport.reportCode,
      reporterId: existingReport.reporterId,
      locationId: locationId,
      assetId: assetId,
      issueCategoryId: issueCategoryId,
      title: title.trim(),
      description: description.trim(),
      priority: existingReport.priority,
      currentStatus: existingReport.currentStatus,
      reportedAt: existingReport.reportedAt,
      resolvedAt: existingReport.resolvedAt,
      syncStatus: nextLocalSyncStatus,
    );

    final db = await LocalDatabase().database;

    // 1. Update local SQLite cache first.
    await db.update(
      'cached_reports',
      {
        'location_id': updatedReport.locationId,
        'asset_id': updatedReport.assetId,
        'issue_category_id': updatedReport.issueCategoryId,
        'title': updatedReport.title,
        'description': updatedReport.description,
        'sync_status': nextLocalSyncStatus,
      },
      where: 'user_id = ? AND report_id = ?',
      whereArgs: [userId, existingReport.reportId],
    );

    final allReports = await _getLocalReportsByUser(userId);
    return allReports.firstWhere(
          (r) => r.reportId == existingReport.reportId,
      orElse: () => updatedReport,
    );
  }

  // Push pending local mutations and pull latest remote reports into SQLite.
  Future<List<MaintenanceReport>> syncAndGetReports(
      String reporterId, {void Function(String, String)? onConflict, bool pushPending = true,
  }) async {
    if (pushPending) {
      await _pushUnsyncedReports(
        reporterId,
        onConflict: onConflict,
      );
    }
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

      final db = await LocalDatabase().database;
      await db.transaction((txn) async {
        for (final report in remoteReports) {
          final existing = await txn.query(
            'cached_reports',
            columns: ['sync_status'],
            where: 'user_id = ? AND report_id = ?',
            whereArgs: [reporterId, report.reportId],
          );
          if (existing.isEmpty || existing.first['sync_status'] == 'synced') {
            await txn.insert(
              'cached_reports',
              {...report.toSqliteMap(), 'user_id': reporterId},
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
      });
    } catch (_) {
      // Fall back to local SQLite records when offline.
    }

    return _getLocalReportsByUser(reporterId);
  }

  //history synchronization helper
  Future<void> _pushQueuedStatusHistory(
      Database db,
      MaintenanceReport report,
      String reporterId,
  ) async {
    final historyRows = await db.query(
      'cached_report_history',
      where: 'user_id = ? AND report_id = ? '
          'AND changed_by = ? AND new_status = ?',
      whereArgs: [
        reporterId,
        report.reportId,
        reporterId,
        report.currentStatus,
      ],
      orderBy: 'changed_at DESC',
      limit: 1,
    );
    if (historyRows.isEmpty) {
      throw StateError('Pending status history not found.');
    }
    final entry = ReportStatusHistoryItem.fromMap(
      historyRows.first,
    );
    await _supabase
        .from('report_status_history')
        .upsert(
      entry.toMap(),
      ignoreDuplicates: true,
    );
  }

  // Upload queued offline creations, content edits, and status updates to Supabase.
  //
  Future<void> _pushUnsyncedReports(
      String reporterId, {
        void Function(String, String)? onConflict,
      }) async {
    final db = await LocalDatabase().database;
    final rows = await db.query(
      'cached_reports',
      where: 'user_id = ? AND sync_status != ?',
      whereArgs: [reporterId, 'synced'],
      orderBy: 'reported_at ASC',
    );
    final pendingList = rows.map(MaintenanceReport.fromMap).toList();
    for (final report in pendingList) {
      try {
        var remote = await _supabase
            .from('maintenance_reports')
            .select()
            .eq('report_id', report.reportId)
            .eq('reporter_id', reporterId)
            .maybeSingle();
        final targetStatus = report.currentStatus;
        if (report.syncStatus == 'pending_create') {
          if (remote == null) {
            remote = await _supabase
                .from('maintenance_reports')
                .insert({
                  ...report.toSupabaseInsertMap(),
                  'current_status': 'pending',
                })
                .select()
                .single();
          }
          final existingHistory = await _supabase
              .from('report_status_history')
              .select('history_id, old_status')
              .eq('report_id', report.reportId)
              .eq('new_status', 'pending');
          final hasInitialHistory = existingHistory.any(
                (entry) => entry['old_status'] == null,
          );
          if (!hasInitialHistory) {
            final initialHistory = ReportStatusHistoryItem(
              historyId: report.reportId,
              reportId: report.reportId,
              oldStatus: null,
              newStatus: 'pending',
              changedBy: reporterId,
              note: 'Report submitted',
              changedAt: report.reportedAt,
            );
            await _supabase
                .from('report_status_history')
                .upsert(
              initialHistory.toMap(),
              ignoreDuplicates: true,
            );
          }
        }
        if (remote == null) continue;
        if (report.syncStatus == 'pending_history') {
          await _pushQueuedStatusHistory(
            db,
            report,
            reporterId,
          );

          final syncedReport = MaintenanceReport.fromMap(remote);

          await db.insert(
            'cached_reports',
            {
              ...syncedReport.toSqliteMap(),
              'user_id': reporterId,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );

          continue;
        }
        final expectedStatus =
        targetStatus == 'reopened'
            ? 'resolved'
            : 'pending';

        final orders = await _supabase
            .from('work_orders')
            .select('status')
            .eq('report_id', report.reportId);

        final hasBlockingOrder =
        targetStatus == 'reopened'
            ? orders.any((order) =>
        order['status'] != 'closed' &&
            order['status'] != 'cancelled')
            : orders.isNotEmpty;

        Map<String, dynamic>? updated;

        if (remote['current_status'] == expectedStatus &&
            !hasBlockingOrder &&
            ['pending', 'cancelled', 'reopened']
                .contains(targetStatus)) {
          final payload = <String, dynamic>{};

          if (targetStatus == 'pending') {
            payload.addAll({
              'location_id': report.locationId,
              'asset_id': report.assetId,
              'issue_category_id': report.issueCategoryId,
              'title': report.title,
              'description': report.description,
            });
          } else {
            payload['current_status'] = targetStatus;

            if (targetStatus == 'reopened') {
              payload['resolved_at'] = null;
            }
          }

          updated = await _supabase
              .from('maintenance_reports')
              .update(payload)
              .eq('report_id', report.reportId)
              .eq('reporter_id', reporterId)
              .eq('current_status', expectedStatus)
              .select()
              .maybeSingle();
        }

        if (updated == null) {
          final latest = await _supabase
              .from('maintenance_reports')
              .select()
              .eq('report_id', report.reportId)
              .eq('reporter_id', reporterId)
              .single();

          final remoteHistory = await _supabase
              .from('report_status_history')
              .select()
              .eq('report_id', report.reportId);

          final latestReport =
          MaintenanceReport.fromMap(latest);

          await db.transaction((txn) async {
            await txn.insert(
              'cached_reports',
              {
                ...latestReport.toSqliteMap(),
                'user_id': reporterId,
              },
              conflictAlgorithm: ConflictAlgorithm.replace,
            );

            await txn.delete(
              'cached_report_history',
              where: 'user_id = ? AND report_id = ?',
              whereArgs: [reporterId, report.reportId],
            );

            for (final entry in remoteHistory) {
              final history =
              ReportStatusHistoryItem.fromMap(entry);

              await txn.insert(
                'cached_report_history',
                {...history.toMap(), 'user_id': reporterId},
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
            }
          });

          onConflict?.call(
            report.reportId,
            '${report.reportCode}: Local changes rejected '
                'because the report has changed remotely.',
          );

          continue;
        }

        if (targetStatus != 'pending') {
          await db.update(
            'cached_reports',
            {'sync_status': 'pending_history'},
            where: 'user_id = ? AND report_id = ?',
            whereArgs: [reporterId, report.reportId],
          );
          await _pushQueuedStatusHistory(
            db,
            report,
            reporterId,
          );
        }
        final syncedReport = MaintenanceReport.fromMap(updated);
        await db.insert(
          'cached_reports',
          {
            ...syncedReport.toSqliteMap(),
            'user_id': reporterId,
          },
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      } catch (_) {
        // Preserve queued changes for the next sync attempt.
      }
    }
  }

  // Cancel a 'pending' report (without a WorkOrder) or reopen a 'resolved' report.
  Future<void> transitionReportStatus({
    required MaintenanceReport report,
    required String targetStatus, // 'cancelled' or 'reopened'
    required String userId,
    String? note,
  }) async {
    if (targetStatus == 'cancelled') {
      if (report.currentStatus != 'pending') {
        throw StateError('Only pending reports can be cancelled.');
      }
      final hasWorkOrder = await hasWorkOrderForReport(
        report.reportId,
        syncStatus: report.syncStatus,
      );
      if (hasWorkOrder) {
        throw StateError(
          'Cannot cancel this report because a WorkOrder has already been created.',
        );
      }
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

    final db = await LocalDatabase().database;

    // 1. Update local SQLite state and audit log first.
    await db.transaction((txn) async {
      await txn.update(
        'cached_reports',
        {
          'current_status': targetStatus,

          if (targetStatus == 'reopened')
            'resolved_at': null,

          'sync_status': report.syncStatus == 'pending_create'
              ? 'pending_create'
              : 'pending_update',
        },
        where: 'user_id = ? AND report_id = ?',
        whereArgs: [userId, report.reportId],
      );
      await txn.insert(
        'cached_report_history',
        {...historyItem.toMap(), 'user_id': userId},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    });

  }

  // Fetch reporter-facing status timeline for a specific report.
  Future<List<ReportStatusHistoryItem>> getReportStatusHistory(
      String reportId, {
        String? userId,
      }) async {
    final uid = _resolveUserId(userId);
    final db = await LocalDatabase().database;

    final pending = await db.query(
      'cached_reports',
      columns: ['sync_status'],
      where: 'user_id = ? AND report_id = ? '
          'AND sync_status != ?',
      whereArgs: [uid, reportId, 'synced'],
    );

    if (pending.isNotEmpty) {
      final rows = await db.query(
        'cached_report_history',
        where: 'user_id = ? AND report_id = ?',
        whereArgs: [uid, reportId],
        orderBy: 'changed_at ASC',
      );

      return rows.map(ReportStatusHistoryItem.fromMap).toList();
    }

    try {
      final remoteRaw = await _supabase
          .from('report_status_history')
          .select()
          .eq('report_id', reportId)
          .order('changed_at', ascending: true);

      final items = (remoteRaw as List)
          .map((e) =>
          ReportStatusHistoryItem.fromMap(Map<String, dynamic>.from(e)))
          .toList();

      await db.transaction((txn) async {
        await txn.delete(
          'cached_report_history',
          where: 'user_id = ? AND report_id = ?',
          whereArgs: [uid, reportId],
        );
        for (final item in items) {
          await txn.insert(
            'cached_report_history',
            {...item.toMap(), 'user_id': uid},
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      });

      return items;
    } catch (_) {
      final rows = await db.query(
        'cached_report_history',
        where: 'user_id = ? AND report_id = ?',
        whereArgs: [uid, reportId],
        orderBy: 'changed_at ASC',
      );
      return rows.map(ReportStatusHistoryItem.fromMap).toList();
    }
  }

  // --- Local Drafts (report_drafts) ---

  Future<void> saveDraft(ReportDraft draft) async {
    final db = await LocalDatabase().database;
    await db.insert(
      'report_drafts',
      draft.toSqliteMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<ReportDraft>> getDrafts(String userId) async {
    final db = await LocalDatabase().database;
    final rows = await db.query(
      'report_drafts',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'updated_at DESC',
    );
    return rows.map(ReportDraft.fromMap).toList();
  }

  Future<void> deleteDraft(String userId, String draftId) async {
    final db = await LocalDatabase().database;
    await db.delete(
      'report_drafts',
      where: 'user_id = ? AND draft_id = ?',
      whereArgs: [userId, draftId],
    );
  }

  // --- Notifications Cache (cached_notifications) ---

  Future<List<NotificationItem>> syncAndGetNotifications(String userId) async {
    final db = await LocalDatabase().database;

    try {
      final remoteRaw = await _supabase
          .from('notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      final items = (remoteRaw as List)
          .map((e) => NotificationItem.fromMap(Map<String, dynamic>.from(e)))
          .toList();

      await db.transaction((txn) async {
        await txn.delete(
          'cached_notifications',
          where: 'user_id = ?',
          whereArgs: [userId],
        );
        for (final item in items) {
          await txn.insert(
            'cached_notifications',
            item.toSqliteMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      });

      return items;
    } catch (_) {
      final rows = await db.query(
        'cached_notifications',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'created_at DESC',
      );
      return rows.map(NotificationItem.fromMap).toList();
    }
  }

  Future<void> markNotificationAsRead(
      String userId,
      String notificationId,
      ) async {
    final db = await LocalDatabase().database;
    await db.update(
      'cached_notifications',
      {'is_read': 1},
      where: 'user_id = ? AND notification_id = ?',
      whereArgs: [userId, notificationId],
    );

    try {
      await _supabase
          .from('notifications')
          .update({'is_read': true})
          .eq('notification_id', notificationId)
          .eq('user_id', userId);
    } catch (_) {
      // Local read state is already saved; remote sync will refresh later.
    }
  }

  // --- Read-Only Announcements (M3 Interface Contract) ---

  Future<List<AnnouncementItem>> syncAndGetAnnouncements(String userId) async {
    final db = await LocalDatabase().database;

    try {
      String? userCampusId;
      try {
        final profile = await _supabase
            .from('user_profiles')
            .select('campus_id')
            .eq('user_id', userId)
            .maybeSingle();
        userCampusId = profile?['campus_id'] as String?;
      } catch (_) {
        // Continue without campus filter if profile lookup fails.
      }

      final remoteRaw = await _supabase
          .from('announcements')
          .select()
          .order('published_at', ascending: false);

      final allItems = (remoteRaw as List)
          .map((e) => AnnouncementItem.fromMap(Map<String, dynamic>.from(e)))
          .toList();

      // Filter announcements relevant to Reporters (all, reporter role, or user's campus).
      final relevantItems = allItems.where((a) {
        final type = a.targetType.toLowerCase();
        final target = (a.targetId ?? '').toLowerCase();
        if (type == 'all') return true;
        if (type == 'campus') {
          return userCampusId != null &&
              userCampusId.isNotEmpty &&
              target == userCampusId.toLowerCase();
        }
        return false;
      }).toList();

      await db.transaction((txn) async {
        await txn.delete(
          'cached_announcements',
          where: 'user_id = ?',
          whereArgs: [userId],
        );
        for (final item in relevantItems) {
          await txn.insert(
            'cached_announcements',
            item.toSqliteMap(userId),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      });

      return relevantItems;
    } catch (_) {
      final rows = await db.query(
        'cached_announcements',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'published_at DESC',
      );
      return rows.map(AnnouncementItem.fromMap).toList();
    }
  }

  // --- Read-Only Maintenance Events (M2 Interface Contract) ---

  Future<List<MaintenanceEventItem>> syncAndGetMaintenanceEvents(
      String userId,
      ) async {
    final db = await LocalDatabase().database;

    try {
      final remoteRaw = await _supabase
          .from('maintenance_events')
          .select()
          .order('start_at', ascending: false);

      final items = (remoteRaw as List)
          .map(
              (e) => MaintenanceEventItem.fromMap(Map<String, dynamic>.from(e)))
          .where((e) => e.status.toLowerCase() != 'cancelled')
          .toList();

      await db.transaction((txn) async {
        await txn.delete(
          'cached_maintenance_events',
          where: 'user_id = ?',
          whereArgs: [userId],
        );
        for (final item in items) {
          await txn.insert(
            'cached_maintenance_events',
            item.toSqliteMap(userId),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      });

      return items;
    } catch (_) {
      final rows = await db.query(
        'cached_maintenance_events',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'start_at DESC',
      );
      return rows.map(MaintenanceEventItem.fromMap).toList();
    }
  }
}