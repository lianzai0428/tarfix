import 'package:flutter/foundation.dart';

import '../../../core/database/supabase_config.dart';
import '../../../core/enums/maintenance_outcome.dart';
import '../models/maintenance_record.dart';
import '../repositories/maintenance_record_repository.dart';
import 'work_order_provider.dart';

class MaintenanceRecordProvider extends ChangeNotifier {
  final _repository = MaintenanceRecordRepository();

  final String workOrderId;

  MaintenanceRecordProvider({required this.workOrderId});

  List<MaintenanceRecord> _records = [];
  Map<String, dynamic>? _draft;

  bool _isLoading = false;
  bool _isSaving = false;
  bool _disposed = false;

  String? _error;
  final List<String> _warnings = [];

  List<MaintenanceRecord> get records => List.unmodifiable(_records);
  Map<String, dynamic>? get draft =>
      _draft == null ? null : Map.unmodifiable(_draft!);

  bool get hasDraft => _draft != null;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get error => _error;
  String? get warning =>
      _warnings.isEmpty ? null : _warnings.join('\n');

  int get attemptCount => _records.length;
  MaintenanceRecord? get latestRecord =>
      _records.isEmpty ? null : _records.first;

  Future<bool> _run(
      Future<void> Function() action, {
        bool saving = false,
      }) async {
    if (_isLoading || _isSaving || _disposed) return false;

    _isLoading = !saving;
    _isSaving = saving;
    _error = null;
    _warnings.clear();
    notifyListeners();

    try {
      await action();
      return true;
    } catch (e) {
      _error = e.toString();
      return false;
    } finally {
      _isLoading = false;
      _isSaving = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<bool> loadRecords() {
    return _run(() async {
      _records = await _repository.fetchRecords(workOrderId);
    });
  }

  Future<bool> loadDraft() {
    return _run(() async {
      _draft = await _repository.fetchDraft(workOrderId);
    });
  }

  Future<bool> saveDraft({
    required String findings,
    String? faultCause,
    required String actionTaken,
    MaintenanceOutcome? outcome,
    String? localEvidencePath,
  }) {
    return _run(() async {
      await _repository.saveDraft(
        workOrderId: workOrderId,
        findings: findings,
        faultCause: faultCause,
        actionTaken: actionTaken,
        outcome: outcome,
        localEvidencePath: localEvidencePath,
      );

      try {
        _draft = await _repository.fetchDraft(workOrderId);
      } catch (e) {
        _warnings.add('Draft saved, but refresh failed: $e');
      }
    }, saving: true);
  }

  Future<bool> deleteDraft() {
    return _run(() async {
      await _repository.deleteDraft(workOrderId);
      _draft = null;
    }, saving: true);
  }

  Future<bool> submitMaintenanceRecord({
    required WorkOrderProvider workOrderProvider,
    required String findings,
    String? faultCause,
    required String actionTaken,
    required MaintenanceOutcome outcome,
    String? evidencePath,
  }) {
    return _run(() async {
      final userId = SupabaseConfig.client.auth.currentUser?.id;

      if (userId == null) {
        throw Exception('Please log in first');
      }

      final success = await workOrderProvider.submitMaintenanceRecord(
        workOrderId: workOrderId,
        findings: findings,
        faultCause: faultCause,
        actionTaken: actionTaken,
        outcome: outcome,
        evidencePath: evidencePath,
      );

      if (!success) {
        throw Exception(
          workOrderProvider.error ?? 'Unable to submit maintenance',
        );
      }

      if (workOrderProvider.error != null) {
        _warnings.add(workOrderProvider.error!);
      }

      if (SupabaseConfig.client.auth.currentUser?.id != userId) {
        _warnings.add(
          'Maintenance submitted, but the session changed. '
              'Local draft was not removed.',
        );
        return;
      }

      try {
        await _repository.deleteDraft(workOrderId);
        _draft = null;
      } catch (e) {
        _warnings.add('Maintenance submitted, but draft deletion failed: $e');
      }

      if (_disposed) return;

      try {
        _records = await _repository.fetchRecords(workOrderId);
      } catch (e) {
        _warnings.add('Maintenance submitted, but history refresh failed: $e');
      }
    }, saving: true);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}