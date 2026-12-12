import 'package:sqflite/sqflite.dart';

/// M2 local cache tables. Called from LocalDatabase._onCreate.
/// Schema changes: bump nothing, clear app data and rerun (team convention).
/// These are shared reference data, so no user_id column is needed.
Future<void> createResourceTables(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS resource_campuses (
      campus_id TEXT PRIMARY KEY,
      campus_name TEXT NOT NULL,
      address TEXT,
      status TEXT NOT NULL
    )''');
  await db.execute('''
    CREATE TABLE IF NOT EXISTS resource_asset_categories (
      asset_category_id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      description TEXT
    )''');
  await db.execute('''
    CREATE TABLE IF NOT EXISTS resource_locations (
      location_id TEXT PRIMARY KEY,
      campus_id TEXT NOT NULL,
      parent_location_id TEXT,
      name TEXT NOT NULL,
      location_type TEXT NOT NULL,
      status TEXT NOT NULL
    )''');
  await db.execute('''
    CREATE TABLE IF NOT EXISTS resource_assets (
      asset_id TEXT PRIMARY KEY,
      asset_code TEXT NOT NULL,
      asset_name TEXT NOT NULL,
      asset_category_id TEXT NOT NULL,
      location_id TEXT NOT NULL,
      condition TEXT NOT NULL,
      lifecycle_status TEXT NOT NULL,
      is_deleted INTEGER NOT NULL DEFAULT 0,
      registered_at TEXT NOT NULL
    )''');
  await db.execute('''
    CREATE TABLE IF NOT EXISTS resource_events (
      event_id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      event_category TEXT NOT NULL,
      location_id TEXT NOT NULL,
      start_at TEXT NOT NULL,
      end_at TEXT NOT NULL,
      status TEXT NOT NULL,
      created_by TEXT NOT NULL
    )''');
}
