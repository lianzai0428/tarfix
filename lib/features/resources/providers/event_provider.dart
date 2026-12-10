import 'package:flutter/foundation.dart';
import '../models/location.dart';
import '../models/maintenance_event.dart';
import '../repositories/event_repository.dart';
import '../repositories/location_repository.dart';

/// State for the maintenance event list and actions.
class EventProvider extends ChangeNotifier {
  final EventRepository _repository;
  final LocationRepository _locationRepository;

  EventProvider({
    EventRepository? repository,
    LocationRepository? locationRepository,
  })  : _repository = repository ?? EventRepository(),
        _locationRepository = locationRepository ?? LocationRepository();

  List<Location> locations = [];

  List<MaintenanceEvent> _events = [];
  String? statusFilter; // scheduled | ongoing | ended | cancelled, null = all
  bool isLoading = false;
  String? error;

  /// Filtered by the status as it is *now* (derived from the clock), so the
  /// list is right even if the stored status has not been synced yet.
  List<MaintenanceEvent> get events => statusFilter == null
      ? _events
      : _events.where((e) => e.effectiveStatus() == statusFilter).toList();

  String locationName(String id) =>
      locations.where((l) => l.id == id).firstOrNull?.name ?? 'Unknown';

  /// Work orders linked to an event (read-only), e.g. [{work_order_code, status}].
  Future<List<Map<String, dynamic>>> workOrdersFor(String eventId) =>
      _repository.getWorkOrdersForEvent(eventId);

  /// Turns "Bad state: ..." style messages into plain text for the screen.
  String _message(Object e) => e
      .toString()
      .replaceFirst('Bad state: ', '')
      .replaceFirst('Invalid argument(s): ', '')
      .replaceFirst('Exception: ', '');

  MaintenanceEvent? byId(String id) =>
      _events.where((e) => e.id == id).firstOrNull;

  Future<void> load() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      try {
        locations = await _locationRepository.getAllLocations();
      } catch (_) {
        locations = [];
      }
      _events = await _repository.getEvents();
    } catch (e) {
      error = _message(e);
    }
    isLoading = false;
    notifyListeners();
  }

  void setStatusFilter(String? status) {
    statusFilter = status;
    notifyListeners();
  }

  Future<bool> create({
    required String title,
    required String category,
    required String locationId,
    required DateTime startAt,
    required DateTime endAt,
  }) =>
      _write(() => _repository.createEvent(
            title: title.trim(),
            category: category,
            locationId: locationId,
            startAt: startAt,
            endAt: endAt,
          ));

  /// Cancel only. If the event's work order is still open the repository refuses
  /// and [error] says "Cancel the linked work order first".
  Future<bool> cancel(String id) => _write(() => _repository.cancelEvent(id));

  Future<bool> _write(Future<void> Function() action) async {
    error = null;
    try {
      await action();
    } catch (e) {
      error = _message(e);
      notifyListeners();
      return false;
    }
    await load();
    return true;
  }
}
