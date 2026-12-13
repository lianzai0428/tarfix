import 'dart:io';
import '../../reporting/widgets/reporting_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import '../../../core/database/supabase_config.dart';
import '../../../core/enums/maintenance_outcome.dart';
import '../providers/maintenance_record_provider.dart';
import '../providers/work_order_provider.dart';

class MaintenanceRecordFormScreen extends StatefulWidget {
  const MaintenanceRecordFormScreen({super.key});

  @override
  State<MaintenanceRecordFormScreen> createState() =>
      _MaintenanceRecordFormScreenState();
}

class _MaintenanceRecordFormScreenState
    extends State<MaintenanceRecordFormScreen> {

  final _findings = TextEditingController();
  final _cause = TextEditingController();
  final _action = TextEditingController();

  MaintenanceOutcome? _outcome;
  String? _photoPath;

  bool _submitting = false;
  bool _restoring = true;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      final provider = context.read<MaintenanceRecordProvider>();
      await provider.loadDraft();

      if (!mounted) return;

      final draft = provider.draft;

      setState(() {
        if (draft != null) {
          _findings.text = draft['findings'] ?? '';
          _cause.text = draft['fault_cause'] ?? '';
          _action.text = draft['action_taken'] ?? '';
          if (draft['outcome'] != null) {
            _outcome = MaintenanceOutcome.fromString(draft['outcome']);
          }
          _photoPath = draft['local_evidence_path'];
        }
        _restoring = false;
      });
    });
  }

  Future<void> _takePhoto() async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.camera,
      imageQuality: 75,
    );
    if (photo == null) return;
    final directory = await getApplicationDocumentsDirectory();
    final file = await File(photo.path).copy(
      p.join(
        directory.path,
        '${DateTime.now().microsecondsSinceEpoch}${p.extension(photo.path)}',
      ),
    );
    if (!mounted) return;
    setState(() => _photoPath = file.path);
  }

  Future<void> _submit() async {
    final provider = context.read<MaintenanceRecordProvider>();
    final orders = context.read<WorkOrderProvider>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Submit maintenance?'),
        content: const Text('Submit this record for Admin verification?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _submitting = true);
    try {
      String? evidencePath;
      if (_photoPath != null) {
        final supabase = SupabaseConfig.client;
        final userId = supabase.auth.currentUser!.id;
        evidencePath = '$userId/${provider.workOrderId}/${p.basename(_photoPath!)}';
        await supabase.storage
            .from('maintenance-evidence')
            .upload(evidencePath, File(_photoPath!));
      }
      final success = await provider.submitMaintenanceRecord(
        workOrderProvider: orders,
        findings: _findings.text,
        faultCause: _cause.text,
        actionTaken: _action.text,
        outcome: _outcome!,
        evidencePath: evidencePath,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            provider.error ??
                provider.warning ??
                (success ? 'Maintenance submitted' : 'Submission failed'),
          ),
        ),
      );
      if (success) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _deleteDraft() async {
    final provider = context.read<MaintenanceRecordProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete draft?'),
        content: const Text(
          'Your saved draft and current form contents '
              'will be discarded.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final success = await provider.deleteDraft();
    if (!mounted) return;
    if (success) {
      setState(() {
        _findings.clear();
        _cause.clear();
        _action.clear();
        _outcome = null;
        _photoPath = null;
      });
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          provider.error ??
              (success ? 'Draft deleted' : 'Deletion failed'),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _findings.dispose();
    _cause.dispose();
    _action.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MaintenanceRecordProvider>();
    final orders = context.watch<WorkOrderProvider>();
    final busy = _submitting || provider.isSaving;
    return Scaffold(
      appBar: AppBar(title: const Text('Maintenance Record')),
      body: _restoring
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _findings,
            enabled: !busy,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Findings'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _cause,
            enabled: !busy,
            decoration: const InputDecoration(labelText: 'Fault cause'),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _action,
            enabled: !busy,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Action taken'),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<MaintenanceOutcome>(
            key: ValueKey(_outcome),
            isExpanded: true,
            initialValue: _outcome,
            decoration: const InputDecoration(labelText: 'Maintenance outcome',),
            items: [
              for (final outcome in MaintenanceOutcome.values)
                DropdownMenuItem(
                  value: outcome,
                  child: Text(outcome.value.replaceAll('_', ' ')),
                ),
            ],
            onChanged: busy
                ? null
                : (value) => setState(() => _outcome = value),
          ),
          const SizedBox(height: 16),
          if (_photoPath != null && File(_photoPath!).existsSync())
            Image.file(File(_photoPath!), height: 200),
          OutlinedButton.icon(
            onPressed: busy ? null : _takePhoto,
            icon: const Icon(Icons.camera_alt),
            label: const Text('Capture evidence'),
          ),
          if (_photoPath != null)
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() => _photoPath = null),
              child: const Text('Remove photo'),
            ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: busy ? null : () async {
              final success = await provider.saveDraft(
                findings: _findings.text,
                faultCause: _cause.text,
                actionTaken: _action.text,
                outcome: _outcome,
                localEvidencePath: _photoPath,
              );
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    provider.error ??
                        provider.warning ??
                        (success ? 'Draft saved' : 'Saving failed'),
                  ),
                ),
              );
            },
            child: const Text('Save draft'),
          ),
          const SizedBox(height: 8),
          if (provider.hasDraft)
            TextButton.icon(
              onPressed: busy ? null : _deleteDraft,
              icon: const Icon(Icons.delete_outline),
              label: const Text('Delete draft'),
              style: TextButton.styleFrom(
                foregroundColor: Colors.red,
              ),
            ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: busy ||
                orders.isUsingCache ||
                orders.isLoading ||
                orders.isSaving ||
                _outcome == null
                ? null
                : () {
              if (_findings.text.trim().isEmpty ||
                  _action.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Complete findings and action taken'),
                  ),
                );
                return;
              }
              _submit();
            },
            child: ReportingUi.buttonContent(
              loading: busy,
              label: 'Submit maintenance',
              loadingLabel: 'Saving...',
            ),
          ),
          if (orders.isUsingCache)
            const Text('Offline: you can still save a draft.'),
          if (provider.error != null)
            ReportingUi.errorBanner(context, provider.error!,),
        ],
      ),
    );
  }
}