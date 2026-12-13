import 'package:flutter/foundation.dart';
import '../models/asset.dart';
import '../models/asset_category.dart';
import '../models/location.dart';
import '../repositories/asset_repository.dart';
import '../repositories/location_repository.dart';
import '../models/campus.dart';

/// State for the asset list, filters and asset actions.
class AssetProvider extends ChangeNotifier {
  final AssetRepository _repository;
  final LocationRepository _locationRepository;

  AssetProvider({
    AssetRepository? repository,
    LocationRepository? locationRepository,
  })  : _repository = repository ?? AssetRepository(),
        _locationRepository = locationRepository ?? LocationRepository();

  List<Asset> _assets = [];
  List<AssetCategory> categories = [];
  List<Location> locations = [];
  List<Location> _allLocations = [];
  List<Campus> _campuses = [];
  String searchText = '';
  String? categoryFilter; // asset_category_id, null = all
  bool isLoading = false;
  String? error;

  /// Assets after applying the search box and category chip.
  List<Asset> get assets {
    final q = searchText.trim().toLowerCase();
    return _assets.where((a) {
      if (categoryFilter != null && a.categoryId != categoryFilter) return false;
      if (q.isEmpty) return true;
      return a.name.toLowerCase().contains(q) || a.code.toLowerCase().contains(q);
    }).toList();
  }

  String categoryName(String id) =>
      categories.where((c) => c.id == id).firstOrNull?.name ?? 'Unknown';

  String locationName(String id) =>
      LocationRepository.locationPath(
        id,
        _allLocations,
        _campuses,
      );

  Asset? byId(String id) => _assets.where((a) => a.id == id).firstOrNull;

  Future<void> load() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      categories = await _repository.getCategories();
      try {
        _allLocations = await _locationRepository.getAllLocations();
        locations = _allLocations.where((l) => l.status == 'active').toList();
      } catch (_) {
        _allLocations = [];
        locations = [];
      }
      try {
        _campuses = await _locationRepository.getCampuses();
      } catch (_) {
        _campuses = [];
      }
      _assets = await _repository.getAssets();
    } catch (e) {
      error = e.toString();
    }
    isLoading = false;
    notifyListeners();
  }

  void setSearch(String text) {
    searchText = text;
    notifyListeners();
  }

  void setCategoryFilter(String? categoryId) {
    categoryFilter = categoryId;
    notifyListeners();
  }

  Future<bool> add({
    required String code,
    required String name,
    required String categoryId,
    required String locationId,
    String condition = 'good',
    String lifecycleStatus = 'registered',
  }) =>
      _write(() => _repository.addAsset(
            code: code.trim(),
            name: name.trim(),
            categoryId: categoryId,
            locationId: locationId,
            condition: condition,
            lifecycleStatus: lifecycleStatus,
          ));

  /// Explicit admin edit only. Nothing calls this automatically when a report
  /// or work order closes (Asset Independence rule).
  Future<bool> update(String id, Map<String, dynamic> changes) =>
      _write(() => _repository.updateAsset(id, changes));

  /// Soft delete: retire and hide, never remove the row.
  Future<bool> retire(String id) => _write(() => _repository.retireAsset(id));

  Future<bool> _write(Future<void> Function() action) async {
    error = null;
    try {
      await action();
    } catch (e) {
      error = e.toString();
      notifyListeners();
      return false;
    }
    await load();
    return true;
  }


  //M3: extra integration features:

  Future<List<Map<String, dynamic>>> getMaintenanceHistory(
      String assetId,
      ) {
    return _repository.getMaintenanceHistory(assetId);
  }

  Future<List<Map<String, dynamic>>> getReferenceItems(
      String table,
      ) {
    return _repository.getReferenceItems(table);
  }

  Future<void> saveReferenceItem(
      String table,
      String idColumn,
      String? id,
      Map<String, dynamic> data,
      ) {
    return _repository.saveReferenceItem(
      table, idColumn, id, data,
    );
  }

  Future<void> deleteReferenceItem(
      String table,
      String idColumn,
      String id,
      ) {
    return _repository.deleteReferenceItem(
      table, idColumn, id,
    );
  }
}
