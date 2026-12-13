import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/enums/work_order_status.dart';
import '../providers/work_order_provider.dart';
import '../providers/technician_provider.dart';
import 'technician_assignment_screen.dart';
import '../providers/maintenance_record_provider.dart';
import 'maintenance_record_form_screen.dart';
import 'maintenance_verification_screen.dart';
import '../../../core/enums/priority.dart';
import '../models/work_order.dart';
import '../providers/report_lifecycle_provider.dart';
import '../../reporting/widgets/reporting_ui.dart';
import 'package:intl/intl.dart';
import '../models/work_order_history.dart';

class WorkOrderDetailsScreen extends StatelessWidget {
  const WorkOrderDetailsScreen({
    super.key,
    required this.workOrderId,
  });

  final String workOrderId;

  Future<void> _confirmAction(
      BuildContext context, {
        required bool cancel,
  }) async {
    String reason = '';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            cancel
                ? 'Cancel WorkOrder?'
                : 'Start maintenance?',
          ),
          content: cancel ? TextField(
            decoration: const InputDecoration(labelText: 'Cancellation reason',),
            maxLines: 3,
            onChanged: (value) => reason = value,
          ) : const Text('The WorkOrder will be marked as in progress.',),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Back'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !context.mounted) return;
    if (cancel && reason.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cancellation reason is required'),
        ),
      );
      return;
    }
    final provider = context.read<WorkOrderProvider>();
    final success = cancel ? await provider.cancelWorkOrder(
      workOrderId: workOrderId,
      reason: reason,
    ) : await provider.startWorkOrder(workOrderId);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          provider.error ??
              (success ? 'Operation successful' : 'Operation failed'),
        ),
      ),
    );
  }

  Future<void> _editDetails(
      BuildContext context,
      WorkOrder order,
  ) async {
    Priority priority = order.priority;
    DateTime? dueAt = order.dueAt?.toLocal();
    final isEventBased = order.eventId != null;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('Edit WorkOrder Details'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButton<Priority>(
                    isExpanded: true,
                    value: priority,
                    items: Priority.values.map((p) {
                      return DropdownMenuItem(
                        value: p,
                        child: Text(p.name),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => priority = value);
                      }
                    },
                  ),
                  ListTile(
                    title: const Text('Deadline'),
                    subtitle: Text(
                      dueAt == null
                          ? 'Not specified'
                          : DateFormat('dd MMM yyyy, hh:mm a').format(dueAt!),
                    ),
                    trailing: Icon(
                      isEventBased
                          ? Icons.lock_outline
                          : Icons.calendar_month,
                    ),
                    onTap: isEventBased ? null : () async {
                      final now = DateTime.now();
                      final date = await showDatePicker(
                        context: context,
                        initialDate: now,
                        firstDate: now,
                        lastDate: now.add(const Duration(days: 365)),
                      );
                      if (date == null || !context.mounted) return;
                      final time = await showTimePicker(
                        context: context,
                        initialTime: dueAt == null
                            ? const TimeOfDay(hour: 23, minute: 59)
                            : TimeOfDay.fromDateTime(dueAt!),
                      );
                      if (time == null || !context.mounted) return;
                      setState(() {
                        dueAt = DateTime(
                          date.year,
                          date.month,
                          date.day,
                          time.hour,
                          time.minute,
                        );
                      });
                    },
                  ),
                  if (!isEventBased && dueAt != null)
                    TextButton(
                      onPressed: () {
                        setState(() => dueAt = null);
                      },
                      child: const Text('Remove deadline'),
                    ),
                  if (!isEventBased && priority == Priority.high)
                    const Text(
                      'High-priority WorkOrders require a deadline.',
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed:
                  !isEventBased &&
                      priority == Priority.high &&
                      dueAt == null
                      ? null : () => Navigator.pop(dialogContext, true,),
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
    if (confirmed != true || !context.mounted) return;
    final provider = context.read<WorkOrderProvider>();
    final reports = context.read<ReportLifecycleProvider>();
    final success = await provider.updateWorkOrderDetails(
      workOrderId: order.workOrderId,
      priority: priority,
      dueAt: dueAt,
    );
    if (success && order.reportId != null) {
      await reports.loadReports();
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          provider.error ??
              (success ? 'WorkOrder details updated' : 'Update failed'),
        ),
      ),
    );
  }

  void _showHistory(BuildContext context) {
    final provider = context.read<WorkOrderProvider>();
    final technicians = provider.isTechnician
        ? null
        : context.read<TechnicianProvider>();
    String technicianName(String id) {
      final technician = technicians?.findTechnician(id);
      if (technician == null) {
        return 'Name unavailable';
      }
      return technicians!.technicianName(technician);
    }
    final historyFuture = provider.fetchHistory(workOrderId);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('WorkOrder History'),
        content: SizedBox(
          width: double.maxFinite,
          child: FutureBuilder<List<WorkOrderHistory>>(
            future: historyFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState ==
                  ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }
              if (snapshot.hasError) {
                return const Text('Unable to load history');
              }
              final history = snapshot.data ?? [];
              if (history.isEmpty) {
                return const Text('No history available');
              }
              return ListView.separated(
                shrinkWrap: true,
                itemCount: history.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, index) {
                  final item = history[index];
                  final oldStatus = item.oldStatus?.value
                      .replaceAll('_', ' ');
                  final newStatus = item.newStatus.value
                      .replaceAll('_', ' ');
                  final statusChange = oldStatus == null
                      ? newStatus
                      : '$oldStatus → $newStatus';
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      item.isReassignment
                          ? Icons.swap_horiz
                          : Icons.history,
                    ),
                    title: Text(
                      item.isReassignment
                          ? 'Technician reassigned'
                          : statusChange,
                    ),
                    subtitle: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        if (item.isReassignment) ...[
                          Text(statusChange),
                          if (!provider.isTechnician)
                            Text(
                              '${technicianName(item.oldTechnicianId!)}'
                                  ' → '
                                  '${technicianName(item.newTechnicianId!)}',
                            ),
                        ],
                        Text(
                          DateFormat('dd MMM yyyy, hh:mm a')
                              .format(item.changedAt.toLocal()),
                        ),
                        if (item.note != null)
                          Text(item.note!),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkOrderProvider>();
    final order = provider.findWorkOrder(workOrderId);

    if (order == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('WorkOrder')),
        body: Center(
          child: Text(
            provider.isLoading
                ? 'Loading...'
                : provider.error ?? 'WorkOrder unavailable',
          ),
        ),
      );
    }
    String technicianName = 'Unassigned';
    if (order.technicianId != null) {
      if (provider.isTechnician) {
        technicianName = 'You';
      } else {
        final technicians = context.watch<TechnicianProvider>();
        final technician = technicians.findTechnician(order.technicianId!,);
        technicianName = technician == null ? 'Name unavailable' : technicians.technicianName(technician);
      }
    }
    final canOperate = !provider.isSaving &&
        !provider.isLoading &&
        !provider.isUsingCache;

    return Scaffold(
      appBar: AppBar(
        title: Text(order.workOrderCode),
        actions: [
          if (!provider.isTechnician && order.isActive)
            IconButton(
              icon: const Icon(Icons.edit),
              tooltip: 'Edit WorkOrder Details',
              onPressed: canOperate
                  ? () => _editDetails(context, order)
                  : null,
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: provider.isSaving ? null : provider.loadWorkOrders,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (provider.isUsingCache)
            const Text('Offline — displaying cached information'),
          ReportingUi.sectionCard(context,
            title: 'WorkOrder Overview',
            icon: Icons.assignment_outlined,
            children: [
              Text(
                provider.sourceTitle(order),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ReportingUi.statusBadge(order.status.value),
                  ReportingUi.statusBadge(order.priority.name),
                  if (order.isOverdue)
                    ReportingUi.statusBadge('overdue'),
                ],
              ),
              const Divider(height: 24),
              ReportingUi.detailField(context, 'Maintenance instructions', order.instructions,),
              ReportingUi.detailField(
                context,
                order.reportId != null ? 'Source Report' : 'Source Event',
                order.reportId != null
                    ? (provider.sourceReportCode(order) ?? order.reportId!)
                    : order.eventId!,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ReportingUi.sectionCard(
            context,
            title: 'Assignment & Location',
            icon: Icons.engineering_outlined,
            children: [
              ReportingUi.detailField(context, 'Technician', technicianName,),
              ReportingUi.detailField(context, 'Campus', provider.sourceCampusName(order) ?? 'Unavailable',),
              ReportingUi.detailField(context, 'Location', provider.sourceLocationName(order) ?? 'Unavailable',),
            ],
          ),
          const SizedBox(height: 12),
          ReportingUi.sectionCard(
            context,
            title: 'Schedule',
            icon: Icons.calendar_month_outlined,
            children: [
              ReportingUi.detailField(
                context,
                'Created at',
                DateFormat('dd MMM yyyy, hh:mm a').format(order.createdAt.toLocal()),
              ),
              if (order.eventId != null) ...[
                ReportingUi.detailField(
                  context,
                  'Scheduled start',
                  provider.sourceEventStartAt(order) == null
                      ? 'Unavailable'
                      : DateFormat('dd MMM yyyy, hh:mm a').format(
                    provider.sourceEventStartAt(order)!.toLocal(),
                  ),
                ),
                ReportingUi.detailField(
                  context,
                  'Scheduled end',
                  provider.sourceEventEndAt(order) == null
                      ? 'Unavailable'
                      : DateFormat('dd MMM yyyy, hh:mm a').format(
                    provider.sourceEventEndAt(order)!.toLocal(),
                  ),
                ),
              ],
              ReportingUi.detailField(context, 'Deadline',
                order.dueAt == null
                    ? 'Not specified'
                    : DateFormat('dd MMM yyyy, hh:mm a')
                    .format(order.dueAt!.toLocal()),
              ),
              if (order.isOverdue)
                Text('This WorkOrder is overdue.',
                  style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.bold,),
                ),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: provider.isUsingCache
                ? null
                : () => _showHistory(context),
            icon: const Icon(Icons.history),
            label: const Text('View WorkOrder History'),
          ),
          const Divider(),
          if (!provider.isTechnician &&
              (order.status == WorkOrderStatus.pending ||
                  order.status == WorkOrderStatus.assigned ||
                  order.status == WorkOrderStatus.inProgress))
            FilledButton(
              onPressed: canOperate
                  ? () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TechnicianAssignmentScreen(
                      workOrderId: workOrderId,
                      isReassignment:
                      order.status != WorkOrderStatus.pending,
                    ),
                  ),
                );
              }
                  : null,
              child: Text(
                order.status == WorkOrderStatus.pending ? 'Assign Technician' : 'Reassign Technician',
              ),
            ),
          if (!provider.isTechnician && order.isActive)
            OutlinedButton(
              onPressed: canOperate
                  ? () => _confirmAction(context, cancel: true)
                  : null,
              child: const Text('Cancel WorkOrder'),
            ),
          if (provider.isTechnician &&
              order.status == WorkOrderStatus.assigned)
            FilledButton(
              onPressed: canOperate
                  ? () => _confirmAction(context, cancel: false)
                  : null,
              child: const Text('Start maintenance'),
            ),
          if (provider.isTechnician &&
              order.status == WorkOrderStatus.inProgress)
            FilledButton.icon(
              onPressed: provider.isSaving || provider.isLoading
                  ? null
                  : () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChangeNotifierProvider(
                      create: (_) => MaintenanceRecordProvider(
                        workOrderId: order.workOrderId,
                      ),
                      child: const MaintenanceRecordFormScreen(),
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.assignment),
              label: const Text('Maintenance Record'),
            ),
          if (order.startedAt != null)
            OutlinedButton.icon(
              onPressed: canOperate
                  ? () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChangeNotifierProvider(
                      create: (_) => MaintenanceRecordProvider(
                        workOrderId: order.workOrderId,
                      )..loadRecords(),
                      child: const MaintenanceVerificationScreen(),
                    ),
                  ),
                );
              }
                  : null,
              icon: const Icon(Icons.fact_check),
              label: Text(
                !provider.isTechnician && order.status == WorkOrderStatus.awaitingVerification
                    ? 'Verify maintenance'
                    : 'View maintenance records',
              ),
            ),
          if (provider.isSaving)
            const Center(
              child: CircularProgressIndicator(),
            ),
          if (provider.error != null)
            ReportingUi.errorBanner(context, provider.error!,),
        ],
      ),
    );
  }

}