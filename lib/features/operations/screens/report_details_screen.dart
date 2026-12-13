import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/report_lifecycle_provider.dart';
import '../providers/work_order_provider.dart';
import 'work_order_creation_screen.dart';
import 'work_order_details_screen.dart';
import 'package:intl/intl.dart';
import '../../../core/models/report_status_history.dart';
import '../../reporting/widgets/reporting_ui.dart';

class ReportDetailsScreen extends StatelessWidget {
  const ReportDetailsScreen({
    super.key,
    required this.reportId,
  });

  final String reportId;

  Future<void> _confirmAction(
      BuildContext context, {
        required String title,
        required Future<bool> Function(String) action,
        bool requiresReason = true,
  }) async {
    String reason = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(title),
          content: requiresReason
              ? TextField(
            decoration: const InputDecoration(
              labelText: 'Reason',
              border: OutlineInputBorder(),
            ),
            maxLines: 3,
            onChanged: (value) => reason = value,
          )
              : const Text('Are you sure you want to proceed?'),
          actions: [
            TextButton(
              onPressed: () {Navigator.pop(dialogContext, false);},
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
    if (requiresReason && reason.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reason is required')),
      );
      return;
    }
    final provider = context.read<ReportLifecycleProvider>();
    final success = await action(reason.trim());
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? provider.error ?? 'Operation successful'
              : provider.error ?? 'Operation failed',
        ),
      ),
    );
  }

  void _showHistory(BuildContext context) {
    final provider = context.read<ReportLifecycleProvider>();
    final historyFuture = provider.fetchHistory(reportId);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Report Status History'),
        content: SizedBox(
          width: double.maxFinite,
          child: FutureBuilder<List<ReportStatusHistory>>(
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
                  final oldStatus = item.oldStatus?.value.replaceAll('_', ' ');
                  final newStatus = item.newStatus.value.replaceAll('_', ' ');
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history),
                    title: Text(
                      oldStatus == null ? newStatus : '$oldStatus → $newStatus',
                    ),
                    subtitle: Text(
                      '${DateFormat('dd MMM yyyy, hh:mm a')
                          .format(item.changedAt.toLocal())}'
                          '${item.note == null ? '' : '\n${item.note}'}',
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
    final provider = context.watch<ReportLifecycleProvider>();
    final report = provider.findReport(reportId);

    if (report == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Report Details'),
        ),
        body: const Center(
          child: Text('Report not found'),
        ),
      );
    }

    final workOrders = context.watch<WorkOrderProvider>();

    final relatedOrders = workOrders.orders
        .where((order) => order.reportId == reportId)
        .toList();

    final hasActiveOrder = relatedOrders.any((order) => order.isActive);
    final hasCancelledOrder = relatedOrders.any((order) => order.status.value == 'cancelled',);

    final status = report['current_status'];

    final canCreate = !hasActiveOrder &&
          (status == 'pending' ||
              status == 'reopened' ||
              (status == 'in_progress' && hasCancelledOrder));
    final canReject = status == 'pending' && relatedOrders.isEmpty;
    final canCancel = !hasActiveOrder &&
          (status == 'pending' ||
              status == 'in_progress' ||
              status == 'reopened');
    final canReopen = status == 'resolved' && !hasActiveOrder;
    final canClose = status == 'resolved' && !hasActiveOrder;

    return Scaffold(
      appBar: AppBar(
        title: Text(report['report_code']),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ReportingUi.sectionCard(
            context,
            title: 'Report Overview',
            icon: Icons.description_outlined,
            children: [
              Text(
                report['title'],
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ReportingUi.statusBadge(report['current_status'],),
                  ReportingUi.statusBadge(report['priority'],),
                ],
              ),
              const Divider(height: 24),
              ReportingUi.detailField(context, 'Description', report['description'],),
              ReportingUi.detailField(context, 'Issue category', provider.issueCategory(report),),
              ReportingUi.detailField(context, 'Reported at',
                DateFormat('dd MMM yyyy, hh:mm a').format(
                  DateTime.parse(report['reported_at']).toLocal(),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ReportingUi.sectionCard(
            context,
            title: 'Location & Asset',
            icon: Icons.location_on_outlined,
            children: [
              ReportingUi.detailField(context, 'Campus', provider.campusName(report),),
              ReportingUi.detailField(context, 'Location', provider.locationName(report),),
              ReportingUi.detailField(context, 'Asset', provider.assetName(report).isEmpty
                    ? 'No associated asset'
                    : provider.assetName(report),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ReportingUi.sectionCard(
            context,
            title: 'Reporter Information',
            icon: Icons.person_outline,
            children: [
              ReportingUi.detailField(context, 'Reported by', provider.reporterName(report),),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(),
          OutlinedButton.icon(
            onPressed: () => _showHistory(context),
            icon: const Icon(Icons.history),
            label: const Text('View Report Status History'),
          ),
          const Divider(),
          const Text(
            'Associated WorkOrders',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (workOrders.isLoading)
            const Center(
              child: CircularProgressIndicator(),
            )
          else if (workOrders.error != null)
            ListTile(
              title: const Text('Unable to load WorkOrders'),
              trailing: IconButton(
                icon: const Icon(Icons.refresh),
                onPressed: workOrders.loadWorkOrders,
              ),
            )
          else ...[    //spread operator unpack each widget
              if (relatedOrders.isEmpty)
                const Text('No WorkOrders created yet'),
              for (final order in relatedOrders)
                Card(
                  child: ListTile(
                    title: Text(order.workOrderCode),
                    subtitle: Text(order.status.value),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => WorkOrderDetailsScreen(
                            workOrderId: order.workOrderId,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 16),
              if (!provider.isSaving &&
                  !workOrders.isSaving &&
                  !provider.isLoading) ...[
                if (canCreate)
                  FilledButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => WorkOrderCreationScreen(
                            reportId: reportId,
                          ),
                        ),
                      );
                    },
                    child: const Text('Create WorkOrder'),
                  ),
                if (canReject)
                  OutlinedButton(
                    onPressed: () => _confirmAction(
                      context,
                      title: 'Reject this report?',
                      action: (reason) => provider.rejectReport(
                        reportId: reportId,
                        reason: reason,
                      ),
                    ),
                    child: const Text('Reject report'),
                  ),
                if (canCancel)
                  OutlinedButton(
                    onPressed: () => _confirmAction(
                      context,
                      title: 'Cancel this report?',
                      action: (reason) => provider.cancelReport(
                        reportId: reportId,
                        reason: reason,
                      ),
                    ),
                    child: const Text('Cancel report'),
                  ),
                if (canReopen)
                  OutlinedButton(
                    onPressed: () => _confirmAction(
                      context,
                      title: 'Reopen this report?',
                      action: (reason) => provider.reopenReport(
                        reportId: reportId,
                        reason: reason,
                      ),
                    ),
                    child: const Text('Reopen report'),
                  ),
                if (canClose)
                  FilledButton(
                    onPressed: () => _confirmAction(
                      context,
                      title: 'Close this report?',
                      requiresReason: false,
                      action: (_) => provider.closeReport(
                        reportId: reportId,
                      ),
                    ),
                    child: const Text('Close report'),
                  ),
              ],
              if (provider.isSaving)
                const Center(
                  child: CircularProgressIndicator(),
                ),
            ],
        ],
      ),
    );
  }
}