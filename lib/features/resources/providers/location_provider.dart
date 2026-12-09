import 'package:flutter/foundation.dart';
import '../models/campus.dart';
import '../models/location.dart';
import '../repositories/location_repository.dart';

/// State for the location screens: campus > building > floor > room.
class LocationProvider extends ChangeNotifier {
  final LocationRepository _repository;

  LocationProvider({LocationRepository? repository})
      : _repository = repository ?? LocationRepository();

  List<Campus> campuses = [];
  List<Location> _all = []; // every location of the selected campus
  Campus? selectedCampus;
  Location? current; // null = top level (buildings)
  bool isLoading = false;
  String? error;

  Future<void> loadCampuses() async {
    await _run(() async {
      campuses = await _repository.getCampuses();
      selectedCampus ??= campuses.isEmpty ? null : campuses.first;
      if (selectedCampus != null) {
        _all = await _repository.getLocations(selectedCampus!.id);
      }
    });
  }

  Future<void> selectCampus(Campus campus) async {
    selectedCampus = campus;
    current = null;
    await _run(() async {
      _all = await _repository.getLocations(campus.id);
    });
  }

  Future<void> refresh() async {
    final campus = selectedCampus;
    if (campus == null) return loadCampuses();
    await _run(() async {
      _all = await _repository.getLocations(campus.id);
    });
  }

  /// Locations directly under [current] (or the buildings at top level).
  List<Location> get children =>
      _all.where((l) => l.parentId == current?.id).toList();

  /// Path from the campus down to [current], for the breadcrumb.
  List<Location> get breadcrumb {
    final path = <Location>[];
    var node = current;
    while (node != null) {
      path.insert(0, node);
      final parentId = node.parentId;
      node = parentId == null
          ? null
          : _all.where((l) => l.id == parentId).firstOrNull;
    }
    return path;
  }

  /// The type a new child should have, or null if [current] is a room.
  String? get childType {
    switch (current?.type) {
      case null:
        return 'building';
      case 'building':
        return 'floor';
      case 'floor':
        return 'room';
      default:
        return null;
    }
  }

  void open(Location location) {
    current = location;
    notifyListeners();
  }

  /// Go up one level. Returns false when already at the top.
  bool goUp() {
    if (current == null) return false;
    final parentId = current!.parentId;
    current = parentId == null
        ? null
        : _all.where((l) => l.id == parentId).firstOrNull;
    notifyListeners();
    return true;
  }

  Future<bool> add(String name) async {
    final campus = selectedCampus;
    final type = childType;
    if (campus == null || type == null) return false;
    return _write(() => _repository.addLocation(
          campusId: campus.id,
          parentId: current?.id,
          name: name.trim(),
          type: type,
        ));
  }

  Future<bool> rename(Location location, String name) =>
      _write(() => _repository.updateLocation(location.id, name: name.trim()));

  /// Soft delete: set inactive, never remove.
  Future<bool> setActive(Location location, bool active) => _write(() =>
      _repository.updateLocation(location.id,
          status: active ? 'active' : 'inactive'));

  Future<void> _run(Future<void> Function() action) async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      await action();
    } catch (e) {
      error = e.toString();
    }
    isLoading = false;
    notifyListeners();
  }

  /// Runs a write, then reloads. Returns false and sets [error] on failure.
  Future<bool> _write(Future<void> Function() action) async {
    error = null;
    try {
      await action();
    } catch (e) {
      error = e.toString();
      notifyListeners();
      return false;
    }
    await refresh();
    return true;
  }
}
