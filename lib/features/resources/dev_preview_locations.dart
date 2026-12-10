// Preview the Locations screen with sample data, without logging in or touching the database.
// Run from the terminal:  flutter run -t lib/features/resources/dev_preview_locations.dart
import 'package:material_ui/material_ui.dart';
import 'package:tarfix/core/database/supabase_config.dart';
import 'package:tarfix/features/resources/models/campus.dart';
import 'package:tarfix/features/resources/models/location.dart';
import 'package:tarfix/features/resources/providers/location_provider.dart';
import 'package:tarfix/features/resources/repositories/location_repository.dart';
import 'package:tarfix/features/resources/screens/locations_screen.dart';

class _SampleLocationRepository extends LocationRepository {
  @override
  Future<List<Campus>> getCampuses() async => const [
        Campus(id: 'k1', name: 'Main Campus', status: 'active'),
      ];

  @override
  Future<List<Location>> getLocations(String campusId) async => const [
        Location(id: 'b1', campusId: 'k1', name: 'Block A', type: 'building', status: 'active'),
        Location(id: 'b2', campusId: 'k1', name: 'Block B', type: 'building', status: 'active'),
        Location(id: 'f1', campusId: 'k1', parentId: 'b2', name: 'Floor 1', type: 'floor', status: 'active'),
        Location(id: 'f2', campusId: 'k1', parentId: 'b2', name: 'Floor 2', type: 'floor', status: 'inactive'),
        Location(id: 'r1', campusId: 'k1', parentId: 'f1', name: 'Room B101', type: 'room', status: 'active'),
        Location(id: 'r2', campusId: 'k1', parentId: 'f1', name: 'Room B102', type: 'room', status: 'active'),
      ];
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.initialize(); // repositories read the client when created
  runApp(MaterialApp(
    title: 'TARFix locations preview',
    home: LocationsScreen(
      provider: LocationProvider(repository: _SampleLocationRepository())
        ..loadCampuses(),
    ),
  ));
}
