// Preview the Assets List with sample data, without logging in or touching the database.
// Run from the terminal:  flutter run -t lib/features/resources/dev_preview.dart
import 'package:material_ui/material_ui.dart';
import 'package:tarfix/core/database/supabase_config.dart';
import 'package:tarfix/features/resources/models/asset.dart';
import 'package:tarfix/features/resources/models/asset_category.dart';
import 'package:tarfix/features/resources/models/location.dart';
import 'package:tarfix/features/resources/providers/asset_provider.dart';
import 'package:tarfix/features/resources/repositories/asset_repository.dart';
import 'package:tarfix/features/resources/repositories/location_repository.dart';
import 'package:tarfix/features/resources/screens/assets_list_screen.dart';

class _SampleAssetRepository extends AssetRepository {
  @override
  Future<List<AssetCategory>> getCategories() async => const [
        AssetCategory(id: 'c1', name: 'Air Conditioning'),
        AssetCategory(id: 'c2', name: 'Electrical'),
        AssetCategory(id: 'c3', name: 'Lift'),
      ];

  @override
  Future<List<Asset>> getAssets({String? locationId}) async => [
        _asset('1', 'AC-B101-01', 'Air Conditioner 01', 'c1', 'fair', 'active'),
        _asset('2', 'LT-B101-01', 'Ceiling Light 01', 'c2', 'good', 'active'),
        _asset('3', 'LF-B-01', 'Lift A', 'c3', 'poor', 'under_maintenance'),
        _asset('4', 'AC-B102-01', 'Air Conditioner 02', 'c1', 'poor', 'retired'),
        _asset('5', 'LT-B102-01', 'Projector Socket', 'c2', 'good', 'registered'),
      ];

  Asset _asset(String id, String code, String name, String cat, String cond,
          String life) =>
      Asset(
        id: id,
        code: code,
        name: name,
        categoryId: cat,
        locationId: 'l1',
        condition: cond,
        lifecycleStatus: life,
        isDeleted: false,
        registeredAt: DateTime(2026, 12, 1),
      );
}

class _SampleLocationRepository extends LocationRepository {
  @override
  Future<List<Location>> getAllLocations() async => const [
        Location(
            id: 'l1',
            campusId: 'k1',
            name: 'Room B101',
            type: 'room',
            status: 'active'),
        Location(
            id: 'l2',
            campusId: 'k1',
            name: 'Room B102',
            type: 'room',
            status: 'active'),
      ];
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SupabaseConfig.initialize(); // repositories read the client when created
  runApp(MaterialApp(
    title: 'TARFix preview',
    home: AssetsListScreen(
      provider: AssetProvider(
        repository: _SampleAssetRepository(),
        locationRepository: _SampleLocationRepository(),
      )..load(),
    ),
  ));
}
