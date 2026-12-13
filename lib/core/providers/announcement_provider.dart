import 'package:flutter/foundation.dart';

import '../enums/announcement_target_type.dart';
import '../models/announcement.dart';
import '../repositories/announcement_repository.dart';

class AnnouncementProvider extends ChangeNotifier {
  final _repository = AnnouncementRepository();

  final bool isAdmin;

  AnnouncementProvider({
    required this.isAdmin,
  });

  List<Announcement> _announcements = [];

  bool _isLoading = false;
  bool _isSaving = false;

  String? _error;
  String? _warning;

  bool _disposed = false;

  // query and filters
  String _searchQuery = '';
  String? _categoryFilter;
  AnnouncementTargetType? _targetFilter;

  //GETTERS
  List<Announcement> get announcements => List.unmodifiable(_announcements);

  List<String> get categories {
    return _announcements
        .map((announcement) => announcement.category)
        .toSet()
        .toList()..sort();
  }

  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;

  String? get error => _error;
  String? get warning => _warning;

  String get searchQuery => _searchQuery;
  String? get categoryFilter => _categoryFilter;
  AnnouncementTargetType? get targetFilter => _targetFilter;

  int get totalCount => _announcements.length;

  int get campusCount => _announcements
      .where((announcement) =>
      announcement.targetType == AnnouncementTargetType.campus)
      .length;

  int get globalCount => _announcements
      .where((announcement) =>
      announcement.targetType == AnnouncementTargetType.all)
      .length;


  List<Announcement> get filteredAnnouncements {
    final query = _searchQuery.trim().toLowerCase();

    return _announcements.where((announcement) {
      final searchableText = [
        announcement.title,
        announcement.message,
        announcement.category,
      ].join(' ').toLowerCase();

      final matchesSearch = query.isEmpty || searchableText.contains(query);

      final matchesCategory = _categoryFilter == null ||
          announcement.category == _categoryFilter;

      final matchesTarget = _targetFilter == null ||
              announcement.targetType == _targetFilter;

      return matchesSearch &&
          matchesCategory &&
          matchesTarget;
    }).toList();
  }

  Announcement? findAnnouncement(
      String announcementId,
  ) {
    for (final announcement in _announcements) {
      if (announcement.announcementId == announcementId) {
        return announcement;
      }
    }

    return null;
  }

  //SETTERS
  void setSearchQuery(String value) {
    _searchQuery = value;
    _notify();
  }

  void setCategoryFilter(String? value) {
    _categoryFilter = value;
    _notify();
  }

  void setTargetFilter(AnnouncementTargetType? value) {
    _targetFilter = value;
    _notify();
  }

  void resetFilters() {
    _searchQuery = '';
    _categoryFilter = null;
    _targetFilter = null;

    _notify();
  }


  void _notify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> _retrieveAnnouncements() async {
    final result = isAdmin
        ? await _repository.fetchAnnouncements()
        : await _repository.fetchMyAnnouncements();

    if (_disposed) return;

    _announcements = result;
  }

  Future<void> loadAnnouncements() async {
    if (_isLoading || _isSaving || _disposed) return;

    _isLoading = true;
    _error = null;
    _warning = null;

    _notify();

    try {
      await _retrieveAnnouncements();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  Future<bool> _runAction(
      Future<void> Function() action,
  ) async {
    if (_isLoading || _isSaving || _disposed) {
      return false;
    }

    if (!isAdmin) {
      _error = 'Admin access required';
      _notify();
      return false;
    }

    _isSaving = true;
    _error = null;
    _warning = null;

    _notify();

    try {
      await action();

      if (_disposed) return true;

      try {
        await _retrieveAnnouncements();
      } catch (e) {
        _warning =
        'Operation succeeded, but refresh failed: $e';
      }

      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isSaving = false;
      _notify();
    }
  }

  Future<bool> publishAnnouncement({
    required String title,
    required String message,
    required String category,
    required AnnouncementTargetType targetType,
    required String? targetId,
    String? eventId,
  }) {
    return _runAction(() async {
      await _repository.publishAnnouncement(
        title: title,
        message: message,
        category: category,
        targetType: targetType,
        targetId: targetId,
        eventId: eventId,
      );
    });
  }

  Future<bool> updateAnnouncement({
    required String announcementId,
    required String title,
    required String message,
    required String category,
    required AnnouncementTargetType targetType,
    required String? targetId,
    required String? eventId,
  }) {
    return _runAction(
          () => _repository.updateAnnouncement(
        announcementId: announcementId,
        title: title,
        message: message,
        category: category,
        targetType: targetType,
        targetId: targetId,
        eventId: eventId,
      ),
    );
  }

  Future<bool> deleteAnnouncement(
      String announcementId,
  ) {
    return _runAction(
          () => _repository.deleteAnnouncement(
        announcementId,
      ),
    );
  }
}