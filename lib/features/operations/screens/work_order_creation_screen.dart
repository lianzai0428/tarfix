import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/enums/priority.dart';
import '../providers/work_order_provider.dart';
import '../providers/report_lifecycle_provider.dart';

class WorkOrderCreationScreen extends StatefulWidget {
  const WorkOrderCreationScreen({
    super.key,
    this.reportId,
    this.eventId,
  });

  final String? reportId;
  final String? eventId;

  @override
  State<WorkOrderCreationScreen> createState() =>
      _WorkOrderCreationScreenState();
}

class _WorkOrderCreationScreenState
    extends State<WorkOrderCreationScreen> {

  final _formKey = GlobalKey<FormState>();

  String _instructions = '';
  Priority _priority = Priority.normal;
  DateTime? _dueAt;

  Future<void> _pickDeadline() async {
    final now = DateTime.now();

    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
    );

    if (date == null || !mounted) return;

    setState(() {
      _dueAt = DateTime(
        date.year, date.month, date.day, 23, 59,
      );
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final provider = context.read<WorkOrderProvider>();
    final reports = context.read<ReportLifecycleProvider>();

    final success = await provider.createWorkOrder(
      reportId: widget.reportId,
      eventId: widget.eventId,
      instructions: _instructions,
      priority: _priority,
      dueAt: _dueAt,
    );

    if (!mounted) return;

    if (success && widget.reportId != null) {
      await reports.loadReports();
    }

    if (!mounted) return;

    final message = success
        ? provider.error ??
        reports.error ??
        'WorkOrder created successfully'
        : provider.error ?? 'Creation failed';

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );

    if (success) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkOrderProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Create WorkOrder'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              decoration: const InputDecoration(
                labelText: 'Maintenance instructions',
                border: OutlineInputBorder(),
              ),
              maxLines: 4,
              onChanged: (value) => _instructions = value,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Instructions are required';
                }
                return null;
              },
            ),

            const SizedBox(height: 16),

            DropdownButton<Priority>(
              isExpanded: true,
              value: _priority,
              items: Priority.values.map((priority) {
                return DropdownMenuItem(
                  value: priority,
                  child: Text(priority.name),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _priority = value);
                }
              },
            ),

            ListTile(
              title: const Text('Deadline'),
              subtitle: Text(
                _dueAt == null
                    ? 'Not selected'
                    : _dueAt.toString(),
              ),
              trailing: const Icon(Icons.calendar_month),
              onTap: _pickDeadline,
            ),

            if (_dueAt != null)
              TextButton(
                onPressed: () {
                  setState(() => _dueAt = null);
                },
                child: const Text('Remove deadline'),
              ),

            if (_priority == Priority.high)
              const Text(
                'High-priority WorkOrders require a deadline.',
              ),

            const SizedBox(height: 16),

            FilledButton(
              onPressed: provider.isSaving ||
                  provider.isLoading ||
                  (_priority == Priority.high && _dueAt == null)
                  ? null
                  : _submit,
              child: Text(
                provider.isSaving
                    ? 'Creating...'
                    : 'Create WorkOrder',
              ),
            ),
          ],
        ),
      ),
    );
  }
}