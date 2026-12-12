// Preview the Events screens with sample data, without logging in or touching the database.
// Run from the terminal:  flutter run -t lib/features/resources/dev_preview_events.dart
import 'package:material_ui/material_ui.dart';
import 'package:tarfix/core/database/supabase_config.dart';
import 'package:tarfix/features/resources/models/location.dart';
import 'package:tarfix/features/resources/models/maintenance_event.dart';
import 'package:tarfix/features/resources/providers/event_provider.dart';
import 'package:tarfix/features/resources/repositories/event_repository.dart';
import 'package:tarfix/features/resources/repositories/location_repository.dart';
import 'package:tarfix/features/resources/screens/events_list_screen.dart';

class _SampleEventRepository extends EventRepository {
  @override
  Future<List<MaintenanceEvent>> getEvents() async {
    final now = DateTime.now();
    return [
      _event('1', 'Block B Renovation', 'Renovation', 'scheduled',
          now.add(const Duration(days: 2)), now.add(const Duration(days: 9))),
      _event('2', 'Lift Servicing', 'Preventive Maintenance', 'scheduled',
          now.subtract(const Duration(hours: 1)), now.add(const Duration(hours: 3))),
      _event('3', 'Water Tank Inspection', 'Inspection', 'scheduled',
          now.subtract(const Duration(days: 3)), now.subtract(const Duration(days: 2))),
      _event('4', 'Library Repainting', 'Renovation', 'cancelled',
          now.add(const Duration(days: 5)), now.add(const Duration(days: 8))),
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getWorkOrdersForEvent(String eventId) async =>
      eventId == '2'
          ? [
              {'work_order_code': 'WO-00012', 'status': 'in_progress'}
            ]
          : [];

  MaintenanceEvent _event(String id, String title, String category, String status,
          DateTime start, DateTime end) =>
      MaintenanceEvent(
        id: id,
        title: title,
        category: category,
        locationId: 'l1',
        startAt: start,
        endAt: end,
        status: status,
        createdBy: 'admin',
      );
}

class _SampleLocationRepository extends LocationRepository {
  @override
  Future<List<Location>> getAllLocations() async => const [
        Location(
            id: 'l1',
            campusId: 'k1',
            name: 'Block B',
            type: 'building',
            status: 'active'),
        Location(
            id: 'l2',
            campusId: 'k1',
            parentId: 'l1',
            name: 'Floor 1',
            type: 'floor',
            status: 'active'),
      ];
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.initialize(); // repositories read the client when created
  runApp(MaterialApp(
    title: 'TARFix events preview',
    home: EventsListScreen(
      provider: EventProvider(
        repository: _SampleEventRepository(),
        locationRepository: _SampleLocationRepository(),
      )..load(),
    ),
  ));
}
