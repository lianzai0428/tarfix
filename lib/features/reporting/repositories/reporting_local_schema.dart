import 'package:sqflite/sqflite.dart';

// Creates all local SQLite tables for the Reporting module (M1).
// Every table enforces a user_id column for multi-account data isolation.
Future<void> createReportingTables(Database db) async {
  // 1. Unsubmitted report drafts
  await db.execute('''
    CREATE TABLE IF NOT EXISTS report_drafts (
      draft_id TEXT PRIMARY KEY,
      user_id TEXT NOT NULL,
      location_id TEXT,
      asset_id TEXT,
      issue_category_id TEXT,
      title TEXT NOT NULL DEFAULT '',
      description TEXT NOT NULL DEFAULT '',
      updated_at TEXT NOT NULL
    )
  ''');

  // 2. Offline cached maintenance reports (includes pending sync queue)
  await db.execute('''
    CREATE TABLE IF NOT EXISTS cached_reports (
      user_id TEXT NOT NULL,
      report_id TEXT NOT NULL,
      report_code TEXT NOT NULL,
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
      sync_status TEXT NOT NULL DEFAULT 'synced',
      PRIMARY KEY (user_id, report_id)
    )
  ''');

  // 3. Offline cached report status timeline
  await db.execute('''
    CREATE TABLE IF NOT EXISTS cached_report_history (
      user_id TEXT NOT NULL,
      history_id TEXT NOT NULL,
      report_id TEXT NOT NULL,
      old_status TEXT,
      new_status TEXT NOT NULL,
      changed_by TEXT NOT NULL,
      note TEXT,
      changed_at TEXT NOT NULL,
      PRIMARY KEY (user_id, history_id)
    )
  ''');

  // 4. Offline cached personal notifications
  await db.execute('''
    CREATE TABLE IF NOT EXISTS cached_notifications (
      user_id TEXT NOT NULL,
      notification_id TEXT NOT NULL,
      report_id TEXT,
      work_order_id TEXT,
      title TEXT NOT NULL,
      message TEXT NOT NULL,
      is_read INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL,
      PRIMARY KEY (user_id, notification_id)
    )
  ''');

  // 5. Offline lookup caches for report submission dropdowns (scoped by user_id)
  await db.execute('''
    CREATE TABLE IF NOT EXISTS cached_issue_categories (
      user_id TEXT NOT NULL,
      issue_category_id TEXT NOT NULL,
      name TEXT NOT NULL,
      description TEXT,
      PRIMARY KEY (user_id, issue_category_id)
    )
  ''');

  await db.execute('''
    CREATE TABLE IF NOT EXISTS cached_locations (
      user_id TEXT NOT NULL,
      location_id TEXT NOT NULL,
      campus_id TEXT NOT NULL,
      parent_location_id TEXT,
      name TEXT NOT NULL,
      location_type TEXT NOT NULL,
      status TEXT NOT NULL,
      PRIMARY KEY (user_id, location_id)
    )
  ''');

  await db.execute('''
    CREATE TABLE IF NOT EXISTS cached_assets (
      user_id TEXT NOT NULL,
      asset_id TEXT NOT NULL,
      asset_code TEXT NOT NULL,
      asset_name TEXT NOT NULL,
      asset_category_id TEXT NOT NULL,
      location_id TEXT NOT NULL,
      condition TEXT NOT NULL,
      lifecycle_status TEXT NOT NULL,
      is_deleted INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (user_id, asset_id)
    )
  ''');

  // 6. Offline read-only cache for campus announcements (M3 read contract)
  await db.execute('''
    CREATE TABLE IF NOT EXISTS cached_announcements (
      user_id TEXT NOT NULL,
      announcement_id TEXT NOT NULL,
      title TEXT NOT NULL,
      message TEXT NOT NULL,
      category TEXT NOT NULL,
      event_id TEXT,
      target_type TEXT NOT NULL,
      target_id TEXT,
      published_at TEXT NOT NULL,
      created_by TEXT NOT NULL,
      PRIMARY KEY (user_id, announcement_id)
    )
  ''');

  // 7. Offline read-only cache for scheduled maintenance events (M2 read contract)
  await db.execute('''
    CREATE TABLE IF NOT EXISTS cached_maintenance_events (
      user_id TEXT NOT NULL,
      event_id TEXT NOT NULL,
      title TEXT NOT NULL,
      event_category TEXT NOT NULL,
      location_id TEXT NOT NULL,
      start_at TEXT NOT NULL,
      end_at TEXT NOT NULL,
      status TEXT NOT NULL,
      created_by TEXT NOT NULL,
      PRIMARY KEY (user_id, event_id)
    )
  ''');

  // Indexes for per-user queries and sync lookups
  await db.execute(
    'CREATE INDEX IF NOT EXISTS IF NOT EXISTS idx_report_drafts_user ON report_drafts(user_id, updated_at DESC)',
  );
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_cached_reports_user ON cached_reports(user_id, reported_at DESC)',
  );
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_cached_reports_sync ON cached_reports(user_id, sync_status)',
  );
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_cached_history_report ON cached_report_history(user_id, report_id, changed_at ASC)',
  );
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_cached_notifications_user ON cached_notifications(user_id, is_read, created_at DESC)',
  );
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_cached_announcements_user ON cached_announcements(user_id, published_at DESC)',
  );
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_cached_events_user ON cached_maintenance_events(user_id, start_at ASC)',
  );
}