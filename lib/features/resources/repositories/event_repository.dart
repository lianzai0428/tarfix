import 'package:sqflite/sqflite.dart';
import '../../../core/database/local_database.dart';
import '../../../core/database/supabase_config.dart';
import '../models/maintenance_event.dart';

class EventRepository {
  final _supabase = SupabaseConfig.client;

  Future<List<MaintenanceEvent>> getEvents() async {
    try {
      // Best-effort: store scheduled -> ongoing -> ended by the clock. Never blocks reading.
      await syncStatuses();
      final rows = await _supabase.from('maintenance_events').select().order('start_at');
      final db = await LocalDatabase().database;
      final batch = db.batch();
      batch.delete('resource_events');
      for (final r in rows) {
        batch.insert('resource_events', MaintenanceEvent.fromJson(r).toJson(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
      return rows.map(MaintenanceEvent.fromJson).toList();
    } catch (_) {
      final db = await LocalDatabase().database;
      final rows = await db.query('resource_events', orderBy: 'start_at');
      return rows.map(MaintenanceEvent.fromJson).toList();
    }
  }

  /// Moves stored statuses forward by the clock. Cancelled events are never touched.
  /// Silently does nothing for users who may not update events.
  Future<void> syncStatuses() async {
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      await _supabase
          .from('maintenance_events')
          .update({'status': 'ended'})
          .inFilter('status', ['scheduled', 'ongoing'])
          .lte('end_at', now);
      await _supabase
          .from('maintenance_events')
          .update({'status': 'ongoing'})
          .eq('status', 'scheduled')
          .lte('start_at', now)
          .gt('end_at', now);
    } catch (_) {}
  }

  /// Work orders created from this event, newest first (read-only for M2).
  /// Returns an empty list when the table cannot be read.
  Future<List<Map<String, dynamic>>> getWorkOrdersForEvent(String eventId) async {
    try {
      final rows = await _supabase
          .from('work_orders')
          .select('work_order_code, status')
          .eq('event_id', eventId)
          .order('created_at', ascending: false);
      return List<Map<String, dynamic>>.from(rows);
    } catch (_) {
      return [];
    }
  }

  Future<void> createEvent({
    required String title,
    required String category,
    required String locationId,
    required DateTime startAt,
    required DateTime endAt,
  }) async {
    if (title.trim().isEmpty) {
      throw ArgumentError('Title is required');
    }
    if (!MaintenanceEvent.categories.contains(category)) {
      throw ArgumentError('Unknown event category');
    }
    if (endAt.isBefore(startAt)) {
      throw ArgumentError('End must not be earlier than start');
    }
    final userId = SupabaseConfig.client.auth.currentUser?.id;
    if (userId == null) throw StateError('Not signed in');
    await _supabase.from('maintenance_events').insert({
      'title': title,
      'event_category': category,
      'location_id': locationId,
      'start_at': startAt.toUtc().toIso8601String(),
      'end_at': endAt.toUtc().toIso8601String(),
      'created_by': userId,
    });
  }

  /// Cancel = status change, never delete. Rules (checked here, in Dart):
  /// only a scheduled or ongoing event can be cancelled, and its work order,
  /// if any, must already be closed or cancelled ("cancel the work order first").
  Future<void> cancelEvent(String id) async {
    final row = await _supabase
        .from('maintenance_events')
        .select('status, start_at, end_at')
        .eq('event_id', id)
        .single();
    final event = MaintenanceEvent.fromJson({
      ...row,
      'event_id': id,
      'title': '',
      'event_category': '',
      'location_id': '',
      'created_by': '',
    });
    final current = event.effectiveStatus();
    if (current != 'scheduled' && current != 'ongoing') {
      throw StateError('Only a scheduled or ongoing event can be cancelled');
    }
    final open = await _supabase
        .from('work_orders')
        .select('work_order_id')
        .eq('event_id', id)
        .not('status', 'in', '(closed,cancelled)');
    if (open.isNotEmpty) {
      throw StateError('Cancel the linked work order first');
    }
    await _supabase
        .from('maintenance_events')
        .update({'status': 'cancelled'}).eq('event_id', id);
  }
}
