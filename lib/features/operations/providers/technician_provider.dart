import 'package:flutter/foundation.dart';

import '../../../core/enums/employment_type.dart';
import '../../../core/enums/priority.dart';
import '../../../core/enums/work_order_status.dart';
import '../models/technician.dart';
import '../models/work_order.dart';
import '../repositories/technician_repository.dart';

class TechnicianProvider extends ChangeNotifier {
  final _repository = TechnicianRepository();

  List<Technician> _technicians = [];
  Map<String, Map<String, dynamic>> _profiles = {};

  bool _isLoading = false;
  bool _isSaving = false;

  String? _error;

  List<Technician> get technicians => List.unmodifiable(_technicians);

  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;

  String? get error => _error;

  bool _disposed = false;

  //query and filters
  String _searchQuery = '';

  EmploymentType? _employmentFilter;
  bool? _activeFilter;
  String? _specializationFilter;
  String? _campusFilter;

  //GETTERS
  String get searchQuery => _searchQuery;
  EmploymentType? get employmentFilter => _employmentFilter;
  bool? get activeFilter => _activeFilter;
  String? get specializationFilter => _specializationFilter;
  String? get campusFilter => _campusFilter;

  List<String> get specializations {
    return _technicians
        .map((technician) => technician.specialization)
        .toSet()  //unique value only
        .toList()..sort(); //cascade operator to return list instead of void
  }

  List<Technician> get filteredTechnicians {
    final query = _searchQuery.trim().toLowerCase();

    final result = _technicians.where((technician) {
      final matchesSearch =
          query.isEmpty ||
              technicianName(technician).toLowerCase().contains(query) ||
              technicianEmail(technician).toLowerCase().contains(query) ||
              (technicianCampusName(technician) ?? '').toLowerCase().contains(query) ||
              technician.specialization.toLowerCase().contains(query) ||
              (technician.companyName ?? '').toLowerCase().contains(query) ||
              (technician.contactInfo ?? '').toLowerCase().contains(query);

      final matchesEmployment =
          _employmentFilter == null || technician.employmentType == _employmentFilter;

      final matchesActive =
          _activeFilter == null || technician.isActive == _activeFilter;

      final matchesSpecialization =
          _specializationFilter == null || technician.specialization == _specializationFilter;

      final matchesCampus =
          _campusFilter == null || technicianCampusId(technician) == _campusFilter;

      return matchesSearch &&
          matchesEmployment &&
          matchesActive &&
          matchesSpecialization &&
          matchesCampus;

    }).toList();

    result.sort((a, b) {
      if (a.isActive != b.isActive) {
        return a.isActive ? -1 : 1; //sort by first if active
      }

      return technicianName(a)
          .toLowerCase()
          .compareTo(
        technicianName(b).toLowerCase(),
      );
    });

    return result;
  }

  Map<String, String> get campusOptions {
    final result = <String, String>{};

    for (final technician in _technicians) {
      final campusId = technicianCampusId(technician);
      final campusName = technicianCampusName(technician);

      if (campusId != null && campusName != null) {
        result[campusId] = campusName;
      }
    }

    return result;
  }

  int get totalCount => _technicians.length;

  int get activeCount => activeTechnicians.length;

  int get inactiveCount => totalCount - activeCount;

  int get internalCount => _technicians
      .where((technician) => technician.employmentType == EmploymentType.internal)
      .length;

  int get externalCount => _technicians
      .where((technician) => technician.employmentType == EmploymentType.external)
      .length;

  List<WorkOrder> getOutstandingJobs(
      String technicianId,
      List<WorkOrder> orders,
  ) {
    return orders.where((order) {
      return order.technicianId == technicianId &&
          (order.status == WorkOrderStatus.assigned ||
              order.status == WorkOrderStatus.inProgress ||
              order.status == WorkOrderStatus.awaitingVerification);
    }).toList();
  }

  int activeJobCount(
      String technicianId,
      List<WorkOrder> orders,
  ) {
    return getOutstandingJobs(
      technicianId,
      orders,
    ).length;
  }

  int workloadScore(
      String technicianId,
      List<WorkOrder> orders,
  ) {
    final jobs = getOutstandingJobs(
      technicianId,
      orders,
    );

    return jobs.fold<int>(0, (total, order) { //initial value zero, (accumulator, current)
      return total + (order.priority == Priority.high ? 2 : 1);
      // fold is iterating each item and combining value
    });
  }

  //profile lookup getters
  String technicianName(Technician technician) {
    return _profiles[technician.userId]?['full_name']
    as String? ?? 'Unknown Technician';
  }

  String technicianEmail(Technician technician) {
    return _profiles[technician.userId]?['email']
    as String? ?? '';
  }

  String? technicianCampusId(Technician technician) {
    return _profiles[technician.userId]?['campus_id']
    as String?;
  }

  String? technicianCampusName(Technician technician) {
    final campus =
    _profiles[technician.userId]?['campuses'];

    return campus?['campus_name'] as String?;
  }

  //SETTERS
  void setSearchQuery(String value) {
    _searchQuery = value;
    _notify();
  }

  void setEmploymentFilter(EmploymentType? value) {
    _employmentFilter = value;
    _notify();
  }

  void setActiveFilter(bool? value) {
    _activeFilter = value;
    _notify();
  }

  void setSpecializationFilter(String? value) {
    _specializationFilter = value;
    _notify();
  }

  void setCampusFilter(String? value) {
    _campusFilter = value;
    _notify();
  }

  void resetFilters() {
    _searchQuery = '';
    _employmentFilter = null;
    _activeFilter = null;
    _specializationFilter = null;
    _campusFilter = null;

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

  Future<void> _retrieveTechnicians() async {
    final technicians = await _repository.fetchTechnicians();

    final profiles = await _repository.fetchTechnicianProfiles(
      technicians.map((t) => t.userId).toList(),
    );

    if (_disposed) return;

    _technicians = technicians;
    _profiles = profiles;
  }

  Future<void> loadTechnicians() async {
    if (_isLoading || _isSaving || _disposed) return;

    _isLoading = true;
    _error = null;

    _notify();

    try {
      await _retrieveTechnicians();
    } catch (e) {
      _error = e.toString();
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  List<Technician> get activeTechnicians => _technicians
          .where((technician) => technician.isActive)
          .toList();

  Technician? findTechnician(String technicianId) {
    for (final technician in _technicians) {
      if (technician.technicianId == technicianId) {
        return technician;
      }
    }
    return null;
  }

  Future<bool> _runAction(
      Future<void> Function() action,
  ) async {
    if (_isSaving || _isLoading || _disposed) {
      return false;
    }

    _isSaving = true;
    _error = null;

    _notify();

    try {
      await action();

      if (_disposed) return true;

      try {
        await _retrieveTechnicians();
      } catch (e) {
        _error =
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

  Future<bool> registerTechnician({
    required String userId,
    required String specialization,
    required EmploymentType employmentType,
    required String? campusId,
    String? contactInfo,
    String? companyName,
  }) {
    return _runAction(() async {
      await _repository.registerTechnician(
        userId: userId,
        specialization: specialization,
        employmentType: employmentType,
        campusId: campusId,
        contactInfo: contactInfo,
        companyName: companyName,
      );
    });
  }

  Future<bool> updateTechnician({
    required String technicianId,
    required String specialization,
    required EmploymentType employmentType,
    required String? campusId,
    String? contactInfo,
    String? companyName,
  }) {
    return _runAction(() => _repository.updateTechnician(
        technicianId: technicianId,
        specialization: specialization,
        employmentType: employmentType,
        campusId: campusId,
        contactInfo: contactInfo,
        companyName: companyName,
      ),
    );
  }

  Future<bool> setTechnicianActive({
    required String technicianId,
    required bool isActive,
  }) {
    return _runAction(() => _repository.setTechnicianActive(
        technicianId: technicianId,
        isActive: isActive,
      ),
    );
  }

}