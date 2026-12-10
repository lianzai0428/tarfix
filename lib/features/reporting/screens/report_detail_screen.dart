import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';
import 'package:tarfix/features/reporting/screens/create_report_screen.dart';

// Displays full report details, status timeline, and edit/cancel/reopen actions.
class ReportDetailScreen extends StatefulWidget {
  final String reportId;
  final String userId;

  const ReportDetailScreen({
    super.key,
    required this.reportId,
    required this.userId,
  });

  @override
  State<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends State<ReportDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<ReportingProvider>();
      provider.loadReportHistory(widget.reportId, userId: widget.userId);
      final matches =
      provider.reports.where((r) => r.reportId == widget.reportId).toList();
      if (matches.isNotEmpty) {
        provider.checkWorkOrderLock(matches.first);
      }
    });
  }

  String _formatStatusLabel(String status) {
    return status
        .split('_')
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  Widget _withMaterialLocalizations(Widget child) {
    return Localizations(
      locale: const Locale('en', 'US'),
      delegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
      child: child,
    );
  }

  Future<void> _showTransitionDialog({
    required MaintenanceReport report,
    required bool isCancel,
  }) async {
    final reasonController = TextEditingController();
    final actionLabel = isCancel ? 'Cancel Report' : 'Reopen Report';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => _withMaterialLocalizations(
        AlertDialog(
          title: Text(actionLabel),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isCancel
                    ? 'Are you sure you want to cancel ${report.reportCode}?'
                    : 'Reopen ${report.reportCode} if the maintenance issue persists.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reasonController,
                decoration: InputDecoration(
                  labelText: isCancel ? 'Reason (Optional)' : 'Reason *',
                  border: const OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Back'),
            ),
            FilledButton(
              onPressed: () {
                if (!isCancel && reasonController.text.trim().isEmpty) {
                  return;
                }
                Navigator.of(dialogContext).pop(true);
              },
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<ReportingProvider>();
    final success = isCancel
        ? await provider.cancelReport(
      report: report,
      userId: widget.userId,
      reason: reasonController.text,
    )
        : await provider.reopenReport(
      report: report,
      userId: widget.userId,
      reason: reasonController.text,
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Report status updated successfully.'
              : (provider.errorMessage ?? 'Action failed.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportingProvider>();
    final matchingReports =
    provider.reports.where((r) => r.reportId == widget.reportId).toList();

    if (matchingReports.isEmpty) {
      return _withMaterialLocalizations(
        Scaffold(
          appBar: AppBar(title: const Text('Report Details')),
          body: const Center(child: Text('Report not found.')),
        ),
      );
    }

    final report = matchingReports.first;
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');
    final hasWorkOrder = provider.hasWorkOrderLock(report.reportId);
    final canEditOrCancel =
        report.currentStatus == 'pending' && !hasWorkOrder && !provider.isCheckingWorkOrder;
    final locationDisplay = provider.resolveLocationPath(
      report.locationId,
      fallbackName: report.locationName,
    );

    return _withMaterialLocalizations(
      Scaffold(
        appBar: AppBar(
          title: Text(report.reportCode),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Chip(
                          label: Text(_formatStatusLabel(report.currentStatus)),
                        ),
                        Chip(
                          label: Text(
                              'Priority: ${_formatStatusLabel(report.priority)}'),
                        ),
                        if (report.syncStatus != 'synced')
                          Chip(
                            backgroundColor: Colors.amber.shade100,
                            label: Text(
                              'Pending Sync',
                              style: TextStyle(color: Colors.amber.shade900),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      report.title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildInfoRow(
                      Icons.category_outlined,
                      'Category',
                      report.categoryName ?? report.issueCategoryId,
                    ),
                    _buildInfoRow(
                      Icons.location_on_outlined,
                      'Location',
                      locationDisplay,
                    ),
                    if (report.assetId != null)
                      _buildInfoRow(
                        Icons.devices_other_outlined,
                        'Asset',
                        report.assetName ?? report.assetId!,
                      ),
                    _buildInfoRow(
                      Icons.access_time,
                      report.syncStatus != 'synced'
                          ? 'Saved Locally'
                          : 'Submitted At',
                      dateFormat.format(report.reportedAt.toLocal()),
                    ),
                    if (report.resolvedAt != null)
                      _buildInfoRow(
                        Icons.check_circle_outline,
                        'Resolved At',
                        dateFormat.format(report.resolvedAt!.toLocal()),
                      ),
                    const Divider(height: 24),
                    Text(
                      'Description',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(report.description),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (report.currentStatus == 'pending' && hasWorkOrder)
              Card(
                color: Colors.blueGrey.shade50,
                child: const ListTile(
                  leading: Icon(Icons.lock_outline),
                  title: Text('Report Locked for Processing'),
                  subtitle: Text(
                    'A WorkOrder has already been created for this report. Editing and cancellation are disabled.',
                  ),
                ),
              ),
            if (report.currentStatus == 'pending' && !hasWorkOrder)
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: (!canEditOrCancel || provider.isSubmitting)
                          ? null
                          : () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => CreateReportScreen(
                              reporterId: widget.userId,
                              editingReport: report,
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit Report'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red.shade700,
                        side: BorderSide(color: Colors.red.shade700),
                      ),
                      onPressed: (!canEditOrCancel || provider.isSubmitting)
                          ? null
                          : () => _showTransitionDialog(
                        report: report,
                        isCancel: true,
                      ),
                      icon: const Icon(Icons.cancel_outlined),
                      label: const Text('Cancel Report'),
                    ),
                  ),
                ],
              ),
            if (report.currentStatus == 'resolved')
              FilledButton.icon(
                onPressed: provider.isSubmitting
                    ? null
                    : () => _showTransitionDialog(
                  report: report,
                  isCancel: false,
                ),
                icon: const Icon(Icons.refresh),
                label: const Text('Reopen Issue'),
              ),
            const SizedBox(height: 20),
            Text(
              'Status History',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            if (provider.reportHistory.isEmpty)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.fiber_new),
                  title: const Text('Submitted (Pending)'),
                  subtitle:
                  Text(dateFormat.format(report.reportedAt.toLocal())),
                ),
              )
            else
              ...provider.reportHistory.map(
                    (item) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.history),
                    title: Text(
                      item.oldStatus != null
                          ? '${_formatStatusLabel(item.oldStatus!)} -> ${_formatStatusLabel(item.newStatus)}'
                          : _formatStatusLabel(item.newStatus),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(dateFormat.format(item.changedAt.toLocal())),
                        if (item.note != null && item.note!.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text('Note: ${item.note}'),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.grey.shade700),
          const SizedBox(width: 8),
          SizedBox(
            width: 95,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}