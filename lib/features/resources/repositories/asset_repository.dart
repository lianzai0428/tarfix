import 'package:sqflite/sqflite.dart';
import '../../../core/database/local_database.dart';
import '../../../core/database/supabase_config.dart';
import '../models/asset.dart';
import '../models/asset_category.dart';

class AssetRepository {
  final _supabase = SupabaseConfig.client;

  Future<List<AssetCategory>> getCategories() async {
    try {
      final rows = await _supabase.from('asset_categories').select().order('name', ascending: true);
      final db = await LocalDatabase().database;
      final batch = db.batch();
      batch.delete('resource_asset_categories');
      for (final r in rows) {
        batch.insert('resource_asset_categories', AssetCategory.fromJson(r).toJson(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
      return rows.map(AssetCategory.fromJson).toList();
    } catch (_) {
      final db = await LocalDatabase().database;
      final rows = await db.query('resource_asset_categories', orderBy: 'name');
      return rows.map(AssetCategory.fromJson).toList();
    }
  }

  /// Non-deleted assets, optionally for one location.
  Future<List<Asset>> getAssets({String? locationId}) async {
    try {
      var query = _supabase.from('assets').select().eq('is_deleted', false);
      if (locationId != null) query = query.eq('location_id', locationId);
      final rows = await query.order('asset_code', ascending: true);
      final db = await LocalDatabase().database;
      final batch = db.batch();
      if (locationId == null) {
        batch.delete('resource_assets');
      } else {
        batch.delete('resource_assets', where: 'location_id = ?', whereArgs: [locationId]);
      }
      for (final r in rows) {
        batch.insert('resource_assets', _toLocalRow(Asset.fromJson(r)),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
      return rows.map(Asset.fromJson).toList();
    } catch (_) {
      final db = await LocalDatabase().database;
      final rows = await db.query('resource_assets',
          where: locationId == null ? 'is_deleted = 0' : 'is_deleted = 0 AND location_id = ?',
          whereArgs: locationId == null ? null : [locationId],
          orderBy: 'asset_code');
      return rows.map(Asset.fromJson).toList();
    }
  }

  Future<void> addAsset({
    required String code,
    required String name,
    required String categoryId,
    required String locationId,
    String condition = 'good',
    String lifecycleStatus = 'registered',
  }) async {
    await _supabase.from('assets').insert({
      'asset_code': code,
      'asset_name': name,
      'asset_category_id': categoryId,
      'location_id': locationId,
      'condition': condition,
      'lifecycle_status': lifecycleStatus,
    });
  }

  /// Explicit update only. Reports/work orders never call this automatically
  /// (Asset Independence rule).
  Future<void> updateAsset(String id, Map<String, dynamic> changes,
  ) async {
    if (changes['lifecycle_status'] == 'retired') {
      changes['is_deleted'] = true;
    }
    await _supabase.from('assets').update(changes).eq('asset_id', id);
  }

  /// Soft delete: flag instead of removing, so report history stays intact.
  Future<void> retireAsset(String id) async {
    await _supabase.from('assets').update({
      'lifecycle_status': 'retired',
      'is_deleted': true,
    }).eq('asset_id', id);
  }

  Map<String, dynamic> _toLocalRow(Asset a) =>
      {...a.toJson(), 'is_deleted': a.isDeleted ? 1 : 0};


  //M3: extra integration features:

  Future<List<Map<String, dynamic>>> getMaintenanceHistory(
      String assetId,
      ) async {
    final rows = await _supabase
        .from('maintenance_reports')
        .select('''
        report_id,
        report_code,
        title,
        current_status,
        reported_at,
        work_orders (
          work_order_id,
          work_order_code,
          status,
          maintenance_records (
            maintenance_record_id,
            findings,
            fault_cause,
            action_taken,
            outcome,
            recorded_at
          )
        )
      ''')
        .eq('asset_id', assetId)
        .order('reported_at', ascending: false);

    return List<Map<String, dynamic>>.from(rows);
  }

  Future<List<Map<String, dynamic>>> getReferenceItems(
      String table,
      ) async {
    final rows = await _supabase
        .from(table)
        .select()
        .order(table == 'campuses' ? 'campus_name' : 'name', ascending: true,);


    return List<Map<String, dynamic>>.from(rows);
  }

  Future<void> saveReferenceItem(
      String table,
      String idColumn,
      String? id,
      Map<String, dynamic> data,
      ) async {
    if (id == null) {
      await _supabase.from(table).insert(data);
    } else {
      await _supabase
          .from(table)
          .update(data)
          .eq(idColumn, id);
    }
  }

  Future<void> deleteReferenceItem(
      String table,
      String idColumn,
      String id,
      ) async {
    await _supabase
        .from(table)
        .delete()
        .eq(idColumn, id);
  }
}
