import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../reporting/widgets/reporting_ui.dart';
import '../../../core/enums/priority.dart';
import '../providers/work_order_provider.dart';
import '../providers/report_lifecycle_provider.dart';
import 'package:intl/intl.dart';

class WorkOrderCreationScreen extends StatefulWidget {
  const WorkOrderCreationScreen({
    super.key,
    this.reportId,
    this.eventId,
    this.eventStartAt,
    this.eventEndAt,
  });

  final String? reportId;
  final String? eventId;
  final DateTime? eventStartAt;
  final DateTime? eventEndAt;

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
    final time = await showTimePicker(
      context: context,
      initialTime: _dueAt == null
          ? const TimeOfDay(hour: 23, minute: 59)
          : TimeOfDay.fromDateTime(_dueAt!),
    );
    if (time == null || !mounted) return;
    setState(() {
      _dueAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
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
      dueAt: widget.eventId != null
          ? widget.eventEndAt
          : _dueAt,
    );

    if (!mounted) return;

    if (success && widget.reportId != null) {
      await reports.loadReports();
    }

    if (!mounted) return;

    final message = success
        ? provider.error ?? reports.error ?? 'WorkOrder created successfully'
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

    final isEventBased = widget.eventId != null;
    final dateFormat = DateFormat('dd MMM yyyy, hh:mm a');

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
            DropdownButtonFormField<Priority>(
              initialValue: _priority,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Priority',
              ),
              items: Priority.values.map((priority) {
                return DropdownMenuItem(
                  value: priority,
                  child: Text(
                    ReportingUi.formatLabel(priority.name),
                  ),
                );
              }).toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _priority = value);
                }
              },
            ),
            if (isEventBased) ...[
              ListTile(
                title: const Text('Scheduled start'),
                subtitle: Text(
                  widget.eventStartAt == null
                      ? 'Unavailable'
                      : dateFormat.format(
                    widget.eventStartAt!.toLocal(),
                  ),
                ),
                leading: const Icon(Icons.event_available),
              ),
              ListTile(
                title: const Text('Deadline'),
                subtitle: Text(
                  widget.eventEndAt == null
                      ? 'Inherited from event'
                      : dateFormat.format(
                    widget.eventEndAt!.toLocal(),
                  ),
                ),
                leading: const Icon(Icons.lock_outline),
              ),
              const Text(
                'The deadline follows the scheduled event end time.',
              ),
            ] else ...[
              ListTile(
                title: const Text('Deadline'),
                subtitle: Text(
                  _dueAt == null
                      ? 'Not selected'
                      : dateFormat.format(_dueAt!),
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
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: provider.isSaving ||
                  provider.isLoading ||
                  (!isEventBased &&
                      _priority == Priority.high &&
                      _dueAt == null)
                  ? null
                  : _submit,
              child: ReportingUi.buttonContent(
                loading: provider.isSaving,
                label: 'Create WorkOrder',
                loadingLabel: 'Creating...',
              ),
            ),
          ],
        ),
      ),
    );
  }
}