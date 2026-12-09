import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/reporting_models.dart';

// Local SQLite database helper for offline-capable reporting and lookup caching.
class ReportingDatabase {
  ReportingDatabase._internal();
  static final ReportingDatabase instance = ReportingDatabase._internal();

  static const String _dbName = 'tarfix_reporting.db';
  static const int _dbVersion = 1;

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);

    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    // 1. Cached issue categories
    await db.execute('''
      CREATE TABLE local_issue_categories (
        issue_category_id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        description TEXT
      )
    ''');

    // 2. Cached active locations
    await db.execute('''
      CREATE TABLE local_locations (
        location_id TEXT PRIMARY KEY,
        campus_id TEXT NOT NULL,
        parent_location_id TEXT,
        name TEXT NOT NULL,
        location_type TEXT NOT NULL,
        status TEXT NOT NULL
      )
    ''');

    // 3. Cached non-deleted assets
    await db.execute('''
      CREATE TABLE local_assets (
        asset_id TEXT PRIMARY KEY,
        asset_code TEXT NOT NULL,
        asset_name TEXT NOT NULL,
        asset_category_id TEXT NOT NULL,
        location_id TEXT NOT NULL,
        condition TEXT NOT NULL,
        lifecycle_status TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');

    // 4. Local maintenance reports (includes offline pending queue)
    await db.execute('''
      CREATE TABLE local_maintenance_reports (
        report_id TEXT PRIMARY KEY,
        report_code TEXT NOT NULL UNIQUE,
        reporter_id TEXT NOT NULL,
        location_id TEXT NOT NULL,
        asset_id TEXT,
        issue_category_id TEXT NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL,
        priority TEXT NOT NULL DEFAULT 'normal',
        current_status TEXT NOT NULL DEFAULT 'pending',
        reported_at TEXT NOT NULL,
        resolved_at TEXT,
        sync_status TEXT NOT NULL DEFAULT 'synced'
      )
    ''');

    // 5. Local report status history
    await db.execute('''
      CREATE TABLE local_report_status_history (
        history_id TEXT PRIMARY KEY,
        report_id TEXT NOT NULL,
        old_status TEXT,
        new_status TEXT NOT NULL,
        changed_by TEXT NOT NULL,
        note TEXT,
        changed_at TEXT NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_local_reports_reporter ON local_maintenance_reports(reporter_id, reported_at DESC)',
    );
    await db.execute(
      'CREATE INDEX idx_local_reports_sync ON local_maintenance_reports(sync_status)',
    );
  }

  // Replace cached lookup tables when fresh data is fetched from Supabase
  Future<void> cacheLookupData({
    required List<IssueCategoryItem> categories,
    required List<LocationItem> locations,
    required List<AssetItem> assets,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('local_issue_categories');
      for (final item in categories) {
        await txn.insert('local_issue_categories', item.toMap());
      }

      await txn.delete('local_locations');
      for (final item in locations) {
        await txn.insert('local_locations', item.toMap());
      }

      await txn.delete('local_assets');
      for (final item in assets) {
        await txn.insert('local_assets', item.toSqliteMap());
      }
    });
  }

  Future<List<IssueCategoryItem>> getCachedIssueCategories() async {
    final db = await database;
    final rows = await db.query('local_issue_categories', orderBy: 'name ASC');
    return rows.map(IssueCategoryItem.fromMap).toList();
  }

  Future<List<LocationItem>> getCachedLocations() async {
    final db = await database;
    final rows = await db.query(
      'local_locations',
      where: 'status = ?',
      whereArgs: ['active'],
      orderBy: 'name ASC',
    );
    return rows.map(LocationItem.fromMap).toList();
  }

  Future<List<AssetItem>> getCachedAssetsByLocation(String locationId) async {
    final db = await database;
    final rows = await db.query(
      'local_assets',
      where: 'location_id = ? AND is_deleted = 0',
      whereArgs: [locationId],
      orderBy: 'asset_name ASC',
    );
    return rows.map(AssetItem.fromMap).toList();
  }

  // Insert or update a single report in SQLite
  Future<void> upsertReport(MaintenanceReport report) async {
    final db = await database;
    await db.insert(
      'local_maintenance_reports',
      report.toSqliteMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // Merge remote synced reports without overwriting unsynced local changes
  Future<void> upsertSyncedReports(List<MaintenanceReport> remoteReports) async {
    final db = await database;
    await db.transaction((txn) async {
      for (final report in remoteReports) {
        final existing = await txn.query(
          'local_maintenance_reports',
          columns: ['sync_status'],
          where: 'report_id = ?',
          whereArgs: [report.reportId],
        );

        if (existing.isEmpty || existing.first['sync_status'] == 'synced') {
          await txn.insert(
            'local_maintenance_reports',
            report.toSqliteMap(),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  // Query all reports belonging to a reporter joined with display names
  Future<List<MaintenanceReport>> getReportsByReporter(String reporterId) async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT
        r.*,
        l.name AS location_name,
        a.asset_name AS asset_name,
        c.name AS category_name
      FROM local_maintenance_reports r
      LEFT JOIN local_locations l ON r.location_id = l.location_id
      LEFT JOIN local_assets a ON r.asset_id = a.asset_id
      LEFT JOIN local_issue_categories c ON r.issue_category_id = c.issue_category_id
      WHERE r.reporter_id = ?
      ORDER BY r.reported_at DESC
    ''', [reporterId]);

    return rows.map(MaintenanceReport.fromMap).toList();
  }

  // Retrieve reports waiting to be uploaded to Supabase
  Future<List<MaintenanceReport>> getUnsyncedReports(String reporterId) async {
    final db = await database;
    final rows = await db.query(
      'local_maintenance_reports',
      where: 'reporter_id = ? AND sync_status != ?',
      whereArgs: [reporterId, 'synced'],
      orderBy: 'reported_at ASC',
    );
    return rows.map(MaintenanceReport.fromMap).toList();
  }

  Future<void> markReportAsSynced(String reportId) async {
    final db = await database;
    await db.update(
      'local_maintenance_reports',
      {'sync_status': 'synced'},
      where: 'report_id = ?',
      whereArgs: [reportId],
    );
  }

  Future<void> updateLocalReportStatus({
    required String reportId,
    required String newStatus,
    required String syncStatus,
  }) async {
    final db = await database;
    await db.update(
      'local_maintenance_reports',
      {
        'current_status': newStatus,
        'sync_status': syncStatus,
      },
      where: 'report_id = ?',
      whereArgs: [reportId],
    );
  }

  Future<void> replaceReportHistory(
      String reportId,
      List<ReportStatusHistoryItem> items,
      ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'local_report_status_history',
        where: 'report_id = ?',
        whereArgs: [reportId],
      );
      for (final item in items) {
        await txn.insert('local_report_status_history', item.toMap());
      }
    });
  }

  Future<void> insertLocalHistory(ReportStatusHistoryItem item) async {
    final db = await database;
    await db.insert(
      'local_report_status_history',
      item.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<ReportStatusHistoryItem>> getLocalHistory(String reportId) async {
    final db = await database;
    final rows = await db.query(
      'local_report_status_history',
      where: 'report_id = ?',
      whereArgs: [reportId],
      orderBy: 'changed_at ASC',
    );
    return rows.map(ReportStatusHistoryItem.fromMap).toList();
  }
}