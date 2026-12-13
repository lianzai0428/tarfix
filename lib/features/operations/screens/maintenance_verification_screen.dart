import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../../core/database/supabase_config.dart';
import '../../../core/enums/work_order_status.dart';
import '../../../core/enums/maintenance_outcome.dart';
import '../providers/maintenance_record_provider.dart';
import '../providers/work_order_provider.dart';
import '../providers/report_lifecycle_provider.dart';
import 'package:intl/intl.dart';
import '../../reporting/widgets/reporting_ui.dart';

class MaintenanceVerificationScreen extends StatelessWidget {
  const MaintenanceVerificationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MaintenanceRecordProvider>();
    final orders = context.watch<WorkOrderProvider>();

    final order = orders.findWorkOrder(provider.workOrderId);
    final latest = provider.latestRecord;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Maintenance Records'),
      ),
      body: provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (provider.error != null)
            ReportingUi.errorBanner(context, provider.error!,),
          if (provider.records.isEmpty &&
              provider.error == null)
            ReportingUi.emptyState(
              icon: Icons.build_outlined,
              title: 'No maintenance records',
              subtitle: 'No maintenance attempts have been submitted yet.',
            ),
          if (provider.records.isNotEmpty)
            Text(
              'Total maintenance attempts: ${provider.attemptCount}',
              style: const TextStyle(
                fontWeight: FontWeight.bold,
              ),
            ),
          for (final record in provider.records)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Attempt ${provider.attemptCount - provider.records.indexOf(record)}'
                          '${record == latest ? ' (Latest)' : ''}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      DateFormat('dd MMM yyyy, hh:mm a')
                          .format(record.recordedAt.toLocal()),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 12),
                    ReportingUi.statusBadge(record.outcome.value),
                    const Divider(height: 24),
                    ReportingUi.detailField(context, 'Findings', record.findings,),
                    ReportingUi.detailField(context, 'Fault cause', record.faultCause ?? 'Not specified',),
                    ReportingUi.detailField(context, 'Action taken', record.actionTaken,),
                    if (record.hasEvidence && !orders.isTechnician)
                      TextButton.icon(
                        icon: const Icon(Icons.image),
                        label: const Text('View evidence'),
                        onPressed: () {
                          final photo = SupabaseConfig.client.storage
                              .from('maintenance-evidence')
                              .createSignedUrl(
                            record.evidencePath!,
                            3600,
                          );
                          showDialog(
                            context: context,
                            builder: (_) => AlertDialog(
                              content: FutureBuilder<String>(
                                future: photo,
                                builder: (context, snapshot) {
                                  if (snapshot.hasError) {
                                    return Text(
                                      snapshot.error.toString(),
                                    );
                                  }
                                  if (!snapshot.hasData) {
                                    return const Center(
                                      child: CircularProgressIndicator(),
                                    );
                                  }
                                  return Image.network(snapshot.data!);
                                },
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
          if (!orders.isTechnician &&
              order?.status ==
                  WorkOrderStatus.awaitingVerification &&
              latest != null) ...[
            if (latest.outcome == MaintenanceOutcome.completed)
              FilledButton(
                onPressed: orders.isSaving || orders.isLoading
                    ? null
                    : () => _verify(context, true),
                child: const Text('Approve maintenance'),
              ),
            OutlinedButton(
              onPressed: orders.isSaving || orders.isLoading
                  ? null
                  : () => _verify(context, false),
              child: const Text('Return for further maintenance'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _verify(BuildContext context, bool approved) async {
    final records = context.read<MaintenanceRecordProvider>();
    final orders = context.read<WorkOrderProvider>();
    final reports = context.read<ReportLifecycleProvider>();
    String note = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          approved ? 'Approve maintenance?' : 'Return maintenance?',
        ),
        content: TextField(
          decoration: InputDecoration(
            labelText: approved ? 'Note (optional)' : 'Reason',
          ),
          onChanged: (value) => note = value,
        ),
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
    if (confirmed != true || !context.mounted) return;
    final success = await orders.verifyWorkOrder(
      workOrderId: records.workOrderId,
      approved: approved,
      note: note,
    );
    if (success && approved) {
      await reports.loadReports();
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          orders.error ??
              reports.error ??
              (success ? 'Verification successful' : 'Verification failed'),
        ),
      ),
    );

    if (success) Navigator.pop(context);
  }
}