import 'package:flutter/foundation.dart';
import '../models/maintenance_event.dart';
import '../repositories/event_repository.dart';

/// State for the maintenance event list and actions.
class EventProvider extends ChangeNotifier {
  final EventRepository _repository;

  EventProvider({EventRepository? repository})
      : _repository = repository ?? EventRepository();

  List<MaintenanceEvent> _events = [];
  String? statusFilter; // scheduled | ongoing | ended | cancelled, null = all
  bool isLoading = false;
  String? error;

  /// Filtered by the status as it is *now* (derived from the clock), so the
  /// list is right even if the stored status has not been synced yet.
  List<MaintenanceEvent> get events => statusFilter == null
      ? _events
      : _events.where((e) => e.effectiveStatus() == statusFilter).toList();

  MaintenanceEvent? byId(String id) =>
      _events.where((e) => e.id == id).firstOrNull;

  Future<void> load() async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      _events = await _repository.getEvents();
    } catch (e) {
      error = e.toString();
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
      error = e.toString();
      notifyListeners();
      return false;
    }
    await load();
    return true;
  }
}
