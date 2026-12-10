import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';
import 'package:tarfix/features/reporting/screens/create_report_screen.dart';
import 'package:tarfix/features/reporting/widgets/reporting_ui.dart';

// Polished report detail view with structured info cards and a vertical status timeline.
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

  Future<void> _showTransitionDialog({
    required MaintenanceReport report,
    required bool isCancel,
  }) async {
    final reasonController = TextEditingController();
    final actionLabel = isCancel ? 'Cancel Report' : 'Reopen Report';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => ReportingUi.withLocalizations(
        AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: Text(actionLabel),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isCancel
                    ? 'Are you sure you want to cancel ${report.reportCode}?'
                    : 'Reopen ${report.reportCode} if the maintenance issue persists.',
                style: const TextStyle(color: ReportingColors.textSecondary),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: reasonController,
                decoration: InputDecoration(
                  labelText: isCancel ? 'Reason (Optional)' : 'Reason *',
                  filled: true,
                  fillColor: ReportingColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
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
              style: FilledButton.styleFrom(
                backgroundColor: isCancel
                    ? const Color(0xFFDC2626)
                    : ReportingColors.primary,
              ),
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
      return ReportingUi.withLocalizations(
        Scaffold(
          backgroundColor: ReportingColors.background,
          appBar: AppBar(
            backgroundColor: ReportingColors.surface,
            title: const Text('Report Details'),
          ),
          body: ReportingUi.emptyState(
            icon: Icons.search_off_rounded,
            title: 'Report not found',
            subtitle: 'This report may have been removed or belongs to another account.',
          ),
        ),
      );
    }

    final report = matchingReports.first;
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');
    final hasWorkOrder = provider.hasWorkOrderLock(report.reportId);
    final canEditOrCancel = report.currentStatus == 'pending' &&
        !hasWorkOrder &&
        !provider.isCheckingWorkOrder;
    final locationDisplay = provider.resolveLocationPath(
      report.locationId,
      fallbackName: report.locationName,
    );
    final statusColor = ReportingUi.statusColor(report.currentStatus);

    return ReportingUi.withLocalizations(
      Scaffold(
        backgroundColor: ReportingColors.background,
        appBar: AppBar(
          backgroundColor: ReportingColors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: Text(
            report.reportCode,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: ReportingColors.textPrimary,
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: ReportingColors.border),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // Header & Details Card
            Container(
              decoration: ReportingUi.cardDecoration(radius: 18),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(height: 5, color: statusColor),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              ReportingUi.statusBadge(report.currentStatus),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: report.priority == 'high'
                                      ? const Color(0xFFFEE2E2)
                                      : ReportingColors.background,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'Priority: ${ReportingUi.formatLabel(report.priority)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: report.priority == 'high'
                                        ? const Color(0xFFDC2626)
                                        : ReportingColors.textSecondary,
                                  ),
                                ),
                              ),
                              if (report.syncStatus != 'synced')
                                ReportingUi.pendingSyncBadge(),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            report.title,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: ReportingColors.textPrimary,
                              height: 1.3,
                            ),
                          ),
                          const SizedBox(height: 16),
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
                            Icons.access_time_rounded,
                            report.syncStatus != 'synced'
                                ? 'Saved Locally'
                                : 'Submitted At',
                            dateFormat.format(report.reportedAt.toLocal()),
                          ),
                          if (report.resolvedAt != null)
                            _buildInfoRow(
                              Icons.check_circle_outline_rounded,
                              'Resolved At',
                              dateFormat.format(report.resolvedAt!.toLocal()),
                            ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 14),
                            child: Divider(
                              height: 1,
                              color: ReportingColors.border,
                            ),
                          ),
                          const Text(
                            'DESCRIPTION',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                              color: ReportingColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: ReportingColors.background,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              report.description,
                              style: const TextStyle(
                                fontSize: 14,
                                height: 1.5,
                                color: ReportingColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Permitted Actions or WorkOrder Lock Notice
            if (report.currentStatus == 'pending' && hasWorkOrder)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: ReportingUi.cardDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderColor: const Color(0xFFCBD5E1),
                  radius: 14,
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      color: Color(0xFF475569),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Report Locked for Processing',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: ReportingColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'A WorkOrder has already been created. Editing and cancellation are disabled.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: ReportingColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            if (report.currentStatus == 'pending' && !hasWorkOrder)
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: ReportingColors.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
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
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text(
                          'Edit Report',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFDC2626),
                          backgroundColor: ReportingColors.surface,
                          side: const BorderSide(color: Color(0xFFFCA5A5)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: (!canEditOrCancel || provider.isSubmitting)
                            ? null
                            : () => _showTransitionDialog(
                          report: report,
                          isCancel: true,
                        ),
                        icon: const Icon(Icons.cancel_outlined, size: 18),
                        label: const Text(
                          'Cancel Report',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            if (report.currentStatus == 'resolved')
              SizedBox(
                height: 46,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: ReportingColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: provider.isSubmitting
                      ? null
                      : () => _showTransitionDialog(
                    report: report,
                    isCancel: false,
                  ),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text(
                    'Reopen Issue',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),

            const SizedBox(height: 22),
            const Text(
              'Status Timeline',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ReportingColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),

            // Connected Vertical Timeline Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: ReportingUi.cardDecoration(radius: 16),
              child: provider.reportHistory.isEmpty
                  ? _buildTimelineNode(
                title: 'Submitted (Pending)',
                timestamp: dateFormat.format(report.reportedAt.toLocal()),
                dotColor: ReportingUi.statusColor('pending'),
                isLast: true,
              )
                  : Column(
                children: [
                  for (int i = 0; i < provider.reportHistory.length; i++)
                    _buildTimelineNode(
                      title: provider.reportHistory[i].oldStatus != null
                          ? '${ReportingUi.formatLabel(provider.reportHistory[i].oldStatus!)} -> ${ReportingUi.formatLabel(provider.reportHistory[i].newStatus)}'
                          : ReportingUi.formatLabel(
                        provider.reportHistory[i].newStatus,
                      ),
                      timestamp: dateFormat.format(
                        provider.reportHistory[i].changedAt.toLocal(),
                      ),
                      note: provider.reportHistory[i].note,
                      dotColor: ReportingUi.statusColor(
                        provider.reportHistory[i].newStatus,
                      ),
                      isLast: i == provider.reportHistory.length - 1,
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: ReportingColors.primarySoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: ReportingColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: ReportingColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: ReportingColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineNode({
    required String title,
    required String timestamp,
    String? note,
    required Color dotColor,
    required bool isLast,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 24,
            child: Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 3),
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: dotColor.withValues(alpha: 0.25),
                      width: 3,
                    ),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: ReportingColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: ReportingColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    timestamp,
                    style: const TextStyle(
                      fontSize: 12,
                      color: ReportingColors.textSecondary,
                    ),
                  ),
                  if (note != null && note.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: ReportingColors.background,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        note,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: ReportingColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}