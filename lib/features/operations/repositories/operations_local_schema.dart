import 'package:sqflite/sqflite.dart';

Future<void> createOperationsTables(Database db) async {
  await db.execute('''
    CREATE TABLE IF NOT EXISTS maintenance_record_drafts (
      user_id TEXT NOT NULL,
      work_order_id TEXT NOT NULL,
      findings TEXT NOT NULL DEFAULT '',
      fault_cause TEXT,
      action_taken TEXT NOT NULL DEFAULT '',
      outcome TEXT,
      local_evidence_path TEXT,
      updated_at TEXT NOT NULL,
      PRIMARY KEY (user_id, work_order_id)
    )
  ''');

  await db.execute('''
    CREATE TABLE IF NOT EXISTS cached_work_orders (
      user_id TEXT NOT NULL,
      work_order_id TEXT NOT NULL,
      work_order_code TEXT NOT NULL,
      report_id TEXT,
      event_id TEXT,
      instructions TEXT NOT NULL,
      priority TEXT NOT NULL,
      technician_id TEXT,
      status TEXT NOT NULL,
      due_at TEXT,
      created_by TEXT NOT NULL,
      created_at TEXT NOT NULL,
      started_at TEXT,
      completed_at TEXT,
      cached_at TEXT NOT NULL,
      PRIMARY KEY (user_id, work_order_id)
    )
  ''');
}