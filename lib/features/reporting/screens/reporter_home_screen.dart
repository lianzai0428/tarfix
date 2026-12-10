import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/core/database/supabase_config.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';
import 'package:tarfix/features/reporting/screens/announcements_events_screen.dart';
import 'package:tarfix/features/reporting/screens/create_report_screen.dart';
import 'package:tarfix/features/reporting/screens/drafts_screen.dart';
import 'package:tarfix/features/reporting/screens/location_asset_browser_screen.dart';
import 'package:tarfix/features/reporting/screens/notifications_screen.dart';
import 'package:tarfix/features/reporting/screens/report_detail_screen.dart';

// Main dashboard for Reporters to view updates, filter/sync reports, browse resources, and create reports.
class ReporterHomeScreen extends StatefulWidget {
  final String? reporterId;
  final VoidCallback? onSignOut;

  const ReporterHomeScreen({
    super.key,
    this.reporterId,
    this.onSignOut,
  });

  @override
  State<ReporterHomeScreen> createState() => _ReporterHomeScreenState();
}

class _ReporterHomeScreenState extends State<ReporterHomeScreen> {
  String _selectedFilter = 'all';

  String get _effectiveReporterId =>
      widget.reporterId ?? SupabaseConfig.client.auth.currentUser?.id ?? '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_effectiveReporterId.isNotEmpty) {
        context.read<ReportingProvider>().initialize(_effectiveReporterId);
      }
    });
  }

  List<MaintenanceReport> _applyFilter(List<MaintenanceReport> reports) {
    if (_selectedFilter == 'all') return reports;
    if (_selectedFilter == 'active') {
      return reports
          .where((r) =>
      r.currentStatus == 'pending' ||
          r.currentStatus == 'in_progress' ||
          r.currentStatus == 'reopened')
          .toList();
    }
    return reports.where((r) => r.currentStatus == _selectedFilter).toList();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange.shade700;
      case 'in_progress':
        return Colors.blue.shade700;
      case 'reopened':
        return Colors.deepPurple.shade600;
      case 'resolved':
        return Colors.green.shade700;
      case 'closed':
        return Colors.grey.shade700;
      case 'rejected':
      case 'cancelled':
        return Colors.red.shade700;
      default:
        return Colors.blueGrey;
    }
  }

  String _formatStatusLabel(String status) {
    return status
        .split('_')
        .map((word) =>
    word.isEmpty ? '' : '${word[0].toUpperCase()}${word.substring(1)}')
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

  Widget _buildCampusUpdatesBanner(
      BuildContext context,
      ReportingProvider provider,
      ) {
    final latestAnnouncement =
    provider.announcements.isNotEmpty ? provider.announcements.first : null;
    final activeEventCount = provider.activeEvents.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
      child: Card(
        color: Colors.deepPurple.shade50,
        margin: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => AnnouncementsEventsScreen(
                  userId: _effectiveReporterId,
                ),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                const Icon(
                  Icons.campaign_outlined,
                  color: Colors.deepPurple,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        latestAnnouncement != null
                            ? latestAnnouncement.title
                            : 'Campus Announcements & Events',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${provider.announcements.length} announcement(s) • $activeEventCount active/scheduled event(s)',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.deepPurple),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportingProvider>();
    final filteredReports = _applyFilter(provider.reports);

    return _withMaterialLocalizations(
      Scaffold(
        appBar: AppBar(
          title: const Text('My Reports'),
          actions: [
            IconButton(
              tooltip: 'Browse Locations & Assets',
              icon: const Icon(Icons.travel_explore),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => LocationAssetBrowserScreen(
                      userId: _effectiveReporterId,
                    ),
                  ),
                );
              },
            ),
            IconButton(
              tooltip: 'Saved Drafts',
              icon: Badge(
                isLabelVisible: provider.draftCount > 0,
                label: Text('${provider.draftCount}'),
                child: const Icon(Icons.drafts_outlined),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => DraftsScreen(userId: _effectiveReporterId),
                  ),
                );
              },
            ),
            IconButton(
              tooltip: 'Notifications',
              icon: Badge(
                isLabelVisible: provider.unreadNotificationCount > 0,
                label: Text('${provider.unreadNotificationCount}'),
                child: const Icon(Icons.notifications_outlined),
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        NotificationsScreen(userId: _effectiveReporterId),
                  ),
                );
              },
            ),
            IconButton(
              tooltip: 'Sync Reports',
              icon: Badge(
                isLabelVisible: provider.pendingSyncCount > 0,
                label: Text('${provider.pendingSyncCount}'),
                child: const Icon(Icons.sync),
              ),
              onPressed: provider.isLoading
                  ? null
                  : () => provider.refreshReports(_effectiveReporterId),
            ),
            if (widget.onSignOut != null)
              IconButton(
                tooltip: 'Sign Out',
                icon: const Icon(Icons.logout),
                onPressed: widget.onSignOut,
              ),
          ],
        ),
        body: Column(
          children: [
            if (provider.pendingSyncCount > 0)
              Container(
                width: double.infinity,
                color: Colors.amber.shade100,
                padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Icon(Icons.cloud_off,
                        size: 18, color: Colors.amber.shade900),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${provider.pendingSyncCount} report(s) saved locally (Pending Sync). Tap sync when online.',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.amber.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            _buildCampusUpdatesBanner(context, provider),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  _buildFilterChip('all', 'All'),
                  const SizedBox(width: 8),
                  _buildFilterChip('active', 'Active'),
                  const SizedBox(width: 8),
                  _buildFilterChip('pending', 'Pending'),
                  const SizedBox(width: 8),
                  _buildFilterChip('in_progress', 'In Progress'),
                  const SizedBox(width: 8),
                  _buildFilterChip('resolved', 'Resolved'),
                  const SizedBox(width: 8),
                  _buildFilterChip('cancelled', 'Cancelled'),
                ],
              ),
            ),
            if (provider.errorMessage != null)
              Padding(
                padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: MaterialBanner(
                  content: Text(provider.errorMessage!),
                  backgroundColor: Colors.red.shade50,
                  actions: [
                    TextButton(
                      onPressed: provider.clearError,
                      child: const Text('Dismiss'),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: provider.isLoading && provider.reports.isEmpty
                  ? const Center(child: CircularProgressIndicator())
                  : RefreshIndicator(
                onRefresh: () =>
                    provider.refreshReports(_effectiveReporterId),
                child: filteredReports.isEmpty
                    ? ListView(
                  children: const [
                    SizedBox(height: 120),
                    Center(
                      child: Text(
                        'No maintenance reports found.\nTap "New Report" to submit an issue.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                )
                    : ListView.builder(
                  padding:
                  const EdgeInsets.fromLTRB(12, 4, 12, 80),
                  itemCount: filteredReports.length,
                  itemBuilder: (context, index) {
                    final report = filteredReports[index];
                    return _buildReportCard(
                      context,
                      provider,
                      report,
                    );
                  },
                ),
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => CreateReportScreen(
                  reporterId: _effectiveReporterId,
                ),
              ),
            );
          },
          icon: const Icon(Icons.add),
          label: const Text('New Report'),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _selectedFilter == value;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        setState(() {
          _selectedFilter = value;
        });
      },
    );
  }

  Widget _buildReportCard(
      BuildContext context,
      ReportingProvider provider,
      MaintenanceReport report,
      ) {
    final statusColor = _statusColor(report.currentStatus);
    final formattedDate =
    DateFormat('dd MMM yyyy, HH:mm').format(report.reportedAt.toLocal());
    final isUnsynced = report.syncStatus != 'synced';
    final locationDisplay = provider.resolveLocationPath(
      report.locationId,
      fallbackName: report.locationName,
    );

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ReportDetailScreen(
                reportId: report.reportId,
                userId: _effectiveReporterId,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    report.reportCode,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey.shade700,
                    ),
                  ),
                  const Spacer(),
                  if (isUnsynced) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.cloud_upload_outlined,
                            size: 14,
                            color: Colors.amber.shade900,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Pending Sync',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.amber.shade900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Container(
                    padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _formatStatusLabel(report.currentStatus),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                report.title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 16),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      locationDisplay,
                      style: Theme.of(context).textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              if (report.categoryName != null) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.category_outlined, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      report.categoryName!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Text(
                isUnsynced
                    ? 'Saved locally: $formattedDate'
                    : 'Submitted: $formattedDate',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}