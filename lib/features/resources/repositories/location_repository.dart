import 'package:sqflite/sqflite.dart';
import '../../../core/database/local_database.dart';
import '../../../core/database/supabase_config.dart';
import '../models/campus.dart';
import '../models/location.dart';

/// Supabase is authoritative. SQLite is a read cache used when offline.
/// Writes are never queued here: they succeed on Supabase or throw.
class LocationRepository {
  final _supabase = SupabaseConfig.client;

  Future<List<Campus>> getCampuses() async {
    try {
      final rows = await _supabase.from('campuses').select().order('campus_name');
      final db = await LocalDatabase().database;
      final batch = db.batch();
      batch.delete('resource_campuses');
      for (final r in rows) {
        batch.insert('resource_campuses', Campus.fromJson(r).toJson(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
      return rows.map(Campus.fromJson).toList();
    } catch (_) {
      final db = await LocalDatabase().database;
      final rows = await db.query('resource_campuses', orderBy: 'campus_name');
      return rows.map(Campus.fromJson).toList();
    }
  }

  /// All locations of one campus (build the tree in the provider).
  Future<List<Location>> getLocations(String campusId) async {
    try {
      final rows = await _supabase
          .from('locations')
          .select()
          .eq('campus_id', campusId)
          .order('name');
      final db = await LocalDatabase().database;
      final batch = db.batch();
      batch.delete('resource_locations', where: 'campus_id = ?', whereArgs: [campusId]);
      for (final r in rows) {
        batch.insert('resource_locations', Location.fromJson(r).toJson(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
      return rows.map(Location.fromJson).toList();
    } catch (_) {
      final db = await LocalDatabase().database;
      final rows = await db.query('resource_locations',
          where: 'campus_id = ?', whereArgs: [campusId], orderBy: 'name');
      return rows.map(Location.fromJson).toList();
    }
  }

  /// Every active location of every campus (for pickers such as the asset form).
  Future<List<Location>> getAllLocations() async {
    try {
      final rows = await _supabase
          .from('locations')
          .select()
          .eq('status', 'active')
          .order('name');
      final db = await LocalDatabase().database;
      final batch = db.batch();
      for (final r in rows) {
        batch.insert('resource_locations', Location.fromJson(r).toJson(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
      return rows.map(Location.fromJson).toList();
    } catch (_) {
      final db = await LocalDatabase().database;
      final rows = await db.query('resource_locations',
          where: "status = 'active'", orderBy: 'name');
      return rows.map(Location.fromJson).toList();
    }
  }

  /// Throws on failure (RLS, trigger or network) so the UI can show the real error.
  Future<void> addLocation({
    required String campusId,
    String? parentId,
    required String name,
    required String type,
  }) async {
    await _validateParent(type, parentId);
    await _supabase.from('locations').insert({
      'campus_id': campusId,
      'parent_location_id': parentId,
      'name': name,
      'location_type': type,
    });
  }

  /// Building has no parent, floor sits under a building, room under a floor.
  Future<void> _validateParent(String type, String? parentId) async {
    if (type == 'building') {
      if (parentId != null) throw ArgumentError('A building has no parent');
      return;
    }
    if (parentId == null) throw ArgumentError('A $type needs a parent');
    final parent = await _supabase
        .from('locations')
        .select('location_type')
        .eq('location_id', parentId)
        .single();
    final parentType = parent['location_type'] as String;
    if (type == 'floor' && parentType != 'building') {
      throw StateError('A floor must be placed under a building');
    }
    if (type == 'room' && parentType != 'floor') {
      throw StateError('A room must be placed under a floor');
    }
  }

  Future<void> updateLocation(String id, {String? name, String? status}) async {
    if (status == 'inactive') {
      final active = await _supabase
          .from('locations')
          .select('location_id')
          .eq('parent_location_id', id)
          .eq('status', 'active');
      if (active.isNotEmpty) {
        throw StateError('Deactivate child locations first');
      }
    }
    final changes = <String, dynamic>{
      'name': ?name,
      'status': ?status,
    };
    if (changes.isEmpty) return;
    await _supabase.from('locations').update(changes).eq('location_id', id);
  }
}
