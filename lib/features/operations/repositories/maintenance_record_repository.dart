import '../../../core/database/supabase_config.dart';
import '../../../core/enums/maintenance_outcome.dart';
import '../../../core/utils/input_helper.dart';
import '../models/maintenance_record.dart';

import 'package:sqflite/sqflite.dart';
import '../../../core/database/local_database.dart';

class MaintenanceRecordRepository {
  final _supabase = SupabaseConfig.client;

  final _localDatabase = LocalDatabase();

  Future<List<MaintenanceRecord>> fetchRecords(
      String workOrderId,
  ) async {
    final response = await _supabase
        .from('maintenance_records')
        .select()
        .eq('work_order_id', workOrderId)
        .order('recorded_at', ascending: false);

    return response
        .map((json) => MaintenanceRecord.fromJson(json))
        .toList();
  }

  Future<MaintenanceRecord?> fetchLatestRecord(
      String workOrderId,
  ) async {
    final response = await _supabase
        .from('maintenance_records')
        .select()
        .eq('work_order_id', workOrderId)
        .order('recorded_at', ascending: false)
        .limit(1)
        .maybeSingle();

    if (response == null) {
      return null;
    }

    return MaintenanceRecord.fromJson(response);
  }

  Future<String> createRecord({
    required String workOrderId,
    required String technicianId,
    required String findings,
    String? faultCause,
    required String actionTaken,
    required MaintenanceOutcome outcome,
    String? evidencePath,
  }) async {
    final response = await _supabase
        .from('maintenance_records')
        .insert({
          'work_order_id': workOrderId,
          'technician_id': technicianId,
          'findings': findings.trim(),
          'fault_cause':
          InputHelper.nullIfEmpty(faultCause),
          'action_taken': actionTaken.trim(),
          'outcome': outcome.value,
          'evidence_path':
          InputHelper.nullIfEmpty(evidencePath),
        })
        .select('maintenance_record_id')
        .single();

    return response['maintenance_record_id'] as String;
  }

  //sqllite methods
  Future<void> saveDraft({
    required String workOrderId,
    required String findings,
    String? faultCause,
    required String actionTaken,
    MaintenanceOutcome? outcome,
    String? localEvidencePath,
  }) async {
    final userId = _supabase.auth.currentUser?.id;
    //this does not send a network request to the Supabase server,
    // it just retrieve local supabase client object

    if (userId == null) {
      throw Exception('Please log in first');
    }

    final db = await _localDatabase.database;

    await db.insert(
      'maintenance_record_drafts',
      {
        'user_id': userId,
        'work_order_id': workOrderId,
        'findings': findings,
        'fault_cause': faultCause,
        'action_taken': actionTaken,
        'outcome': outcome?.value,
        'local_evidence_path': localEvidencePath,
        'updated_at':
        DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
      //replace conflict with new data matching primary key
    );
  }

  Future<Map<String, dynamic>?> fetchDraft(
      String workOrderId,
  ) async {
    final userId = _supabase.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('Please log in first');
    }

    final db = await _localDatabase.database;

    final rows = await db.query(
      'maintenance_record_drafts',
      where: 'user_id = ? AND work_order_id = ?',
      whereArgs: [userId, workOrderId],
      limit: 1,
    );

    if (rows.isEmpty) {
      return null;
    }

    return rows.first;
  }

  Future<List<Map<String, dynamic>>> fetchDrafts() async {
    // fetch all drafts
    final userId = _supabase.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('Please log in first');
    }

    final db = await _localDatabase.database;

    return await db.query(
      'maintenance_record_drafts',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'updated_at DESC',
    );
  }

  Future<void> deleteDraft(
      String workOrderId,
      ) async {
    final userId = _supabase.auth.currentUser?.id;

    if (userId == null) {
      throw Exception('Please log in first');
    }

    final db = await _localDatabase.database;

    await db.delete(
      'maintenance_record_drafts',
      where: 'user_id = ? AND work_order_id = ?',
      whereArgs: [userId, workOrderId],
    );
  }
}