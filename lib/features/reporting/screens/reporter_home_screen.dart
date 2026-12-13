import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/core/database/supabase_config.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';
import 'package:tarfix/core/auth/screens/profile_screen.dart';
import 'package:tarfix/features/reporting/screens/announcements_events_screen.dart';
import 'package:tarfix/features/reporting/screens/create_report_screen.dart';
import 'package:tarfix/features/reporting/screens/drafts_screen.dart';
import 'package:tarfix/features/reporting/screens/location_asset_browser_screen.dart';
import 'package:tarfix/features/reporting/screens/notifications_screen.dart';
import 'package:tarfix/features/reporting/screens/report_detail_screen.dart';
import 'package:tarfix/features/reporting/widgets/reporting_ui.dart';



import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
// Polished main dashboard for Reporters with Dark/Light mode and text scaling support.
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
  RealtimeChannel? _channel;
  Timer? _refreshTimer;

  String get _effectiveReporterId =>
      widget.reporterId ?? SupabaseConfig.client.auth.currentUser?.id ?? '';

  void _subscribeRealtime() {
    final supabase = SupabaseConfig.client;
    final userId = _effectiveReporterId;

    _channel = supabase.channel('reporter-updates-$userId');
    _channel!.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'maintenance_reports',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'reporter_id',
        value: userId,
      ),
      callback: (_) => _scheduleRefresh(),
    );
    _channel!.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'notifications',
      filter: PostgresChangeFilter(
        type: PostgresChangeFilterType.eq,
        column: 'user_id',
        value: userId,
      ),
      callback: (_) => _scheduleRefresh(),
    );
    _channel!.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'announcements',
      callback: (_) => _scheduleRefresh(),
    );
    _channel!.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: 'maintenance_events',
      callback: (_) => _scheduleRefresh(),
    );
    _channel!.subscribe((status, error) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        _scheduleRefresh();
      }
    });
  }

  void _scheduleRefresh() {
    if (!mounted) return;
    _refreshTimer?.cancel();
    _refreshTimer = Timer(
      const Duration(milliseconds: 500),
          () async {
        if (!mounted) return;
        final provider = context.read<ReportingProvider>();
        if (provider.isLoading || provider.isSubmitting) {
          _scheduleRefresh();
          return;
        }
        await provider.refreshRealtime(_effectiveReporterId);
      },
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || _effectiveReporterId.isEmpty) return;
      await context
          .read<ReportingProvider>()
          .initialize(_effectiveReporterId);
      if (mounted) {
        _subscribeRealtime();
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    if (_channel != null) {
      SupabaseConfig.client.removeChannel(_channel!);
    }
    super.dispose();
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportingProvider>();
    final filteredReports = _applyFilter(provider.reports);

    final totalCount = provider.reports.length;
    final activeCount = provider.reports
        .where((r) =>
    r.currentStatus == 'pending' ||
        r.currentStatus == 'in_progress' ||
        r.currentStatus == 'reopened')
        .length;
    final resolvedCount = provider.reports
        .where((r) =>
    r.currentStatus == 'resolved' || r.currentStatus == 'closed')
        .length;

    return ReportingUi.withLocalizations(
      Scaffold(
        backgroundColor: ReportingTheme.background,
        appBar: AppBar(
          backgroundColor: ReportingTheme.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          titleSpacing: 16,
          title: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: ReportingTheme.buttonPrimary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.build_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TARFix',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: ReportingTheme.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    Text(
                      'Campus Maintenance',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: ReportingTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Notifications',
              icon: Badge(
                isLabelVisible: provider.unreadNotificationCount > 0,
                backgroundColor: const Color(0xFFEF4444),
                label: Text('${provider.unreadNotificationCount}'),
                child: Icon(
                  Icons.notifications_none_rounded,
                  color: ReportingTheme.textPrimary,
                ),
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
              tooltip: 'Sync Data',
              icon: Badge(
                isLabelVisible: provider.pendingSyncCount > 0,
                backgroundColor: const Color(0xFFD97706),
                label: Text('${provider.pendingSyncCount}'),
                child: Icon(
                  Icons.sync_rounded,
                  color: ReportingTheme.textPrimary,
                ),
              ),
              onPressed: provider.isLoading
                  ? null
                  : () => provider.refreshReports(_effectiveReporterId),
            ),
            IconButton(
              tooltip: 'Profile',
              icon: Icon(
                Icons.person_outline,
                color: ReportingTheme.textPrimary,
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => Scaffold(
                      appBar: AppBar(
                        title: const Text('Profile'),
                      ),
                      body: const ProfileScreen(),
                    ),
                  ),
                );
              },
            ),
            if (widget.onSignOut != null)
              IconButton(
                tooltip: 'Sign Out',
                icon: Icon(
                  Icons.logout_rounded,
                  color: ReportingTheme.textSecondary,
                ),
                onPressed: widget.onSignOut,
              ),
            const SizedBox(width: 4),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: ReportingTheme.border),
          ),
        ),
        body: provider.isLoading && provider.reports.isEmpty
            ? Center(
          child: CircularProgressIndicator(
            color: ReportingTheme.primary,
          ),
        )
            : RefreshIndicator(
          color: ReportingTheme.primary,
          onRefresh: () => provider.refreshReports(_effectiveReporterId),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              if (provider.pendingSyncCount > 0) ...[
                _buildOfflineBanner(provider),
                const SizedBox(height: 12),
              ],
              if (provider.errorMessage != null) ...[
                _buildErrorBanner(provider),
                const SizedBox(height: 12),
              ],
              _buildSummaryHeroCard(
                total: totalCount,
                active: activeCount,
                resolved: resolvedCount,
              ),
              const SizedBox(height: 14),
              _buildQuickActionsRow(context, provider),
              if (provider.announcements.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildLatestAnnouncementStrip(context, provider),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Text(
                    'My Reports',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: ReportingTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: ReportingTheme.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${filteredReports.length}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: ReportingTheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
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
              const SizedBox(height: 12),
              if (filteredReports.isEmpty)
                Container(
                  decoration: ReportingUi.cardDecoration(),
                  child: ReportingUi.emptyState(
                    icon: Icons.assignment_outlined,
                    title: _selectedFilter == 'all'
                        ? 'No maintenance reports yet'
                        : 'No ${ReportingUi.formatLabel(_selectedFilter).toLowerCase()} reports',
                    subtitle: _selectedFilter == 'all'
                        ? 'Spot an issue on campus? Tap "New Report" below to log it in seconds.'
                        : 'Try selecting another status filter above.',
                  ),
                )
              else
                ...filteredReports.map(
                      (report) => _buildReportCard(context, provider, report),
                ),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: ReportingTheme.buttonPrimary,
          foregroundColor: Colors.white,
          elevation: 3,
          onPressed: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => CreateReportScreen(
                  reporterId: _effectiveReporterId,
                ),
              ),
            );
          },
          icon: const Icon(Icons.add_rounded),
          label: const Text(
            'New Report',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }

  Widget _buildOfflineBanner(ReportingProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: ReportingTheme.warningBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.cloud_off_rounded,
            size: 18,
            color: ReportingTheme.warningText,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${provider.pendingSyncCount} report(s) saved locally (Pending Sync).',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: ReportingTheme.warningText,
              ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: ReportingTheme.warningText,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 32),
            ),
            onPressed: provider.isLoading
                ? null
                : () => provider.refreshReports(_effectiveReporterId),
            child: const Text(
              'Sync',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(ReportingProvider provider) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: ReportingTheme.errorBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: ReportingTheme.errorBorder),
      ),
      child: Row(
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: ReportingTheme.errorText,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              provider.errorMessage!,
              style: TextStyle(
                fontSize: 12,
                color: ReportingTheme.errorText,
              ),
            ),
          ),
          IconButton(
            constraints: const BoxConstraints(),
            padding: const EdgeInsets.all(4),
            icon: Icon(Icons.close, size: 18, color: ReportingTheme.errorText),
            onPressed: provider.clearError,
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryHeroCard({
    required int total,
    required int active,
    required int resolved,
  }) {
    final isDark = ReportingAccessibility.instance.isDarkMode;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [ReportingTheme.heroStart, ReportingTheme.heroEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: isDark
            ? []
            : [
          BoxShadow(
            color: ReportingTheme.heroStart.withValues(alpha: 0.28),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.analytics_outlined, color: Colors.white70, size: 18),
              SizedBox(width: 6),
              Text(
                'Reporting Overview',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _buildHeroStat('Total', '$total'),
              _buildHeroDivider(),
              _buildHeroStat('Active', '$active'),
              _buildHeroDivider(),
              _buildHeroStat('Resolved', '$resolved'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeroStat(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroDivider() {
    return Container(
      width: 1,
      height: 32,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: Colors.white24,
    );
  }

  Widget _buildQuickActionsRow(
      BuildContext context,
      ReportingProvider provider,
      ) {
    final isDark = ReportingAccessibility.instance.isDarkMode;
    final updatesCount =
        provider.announcements.length + provider.activeEvents.length;

    return Row(
      children: [
        Expanded(
          child: _buildQuickActionTile(
            icon: Icons.travel_explore_rounded,
            iconColor:
            isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
            iconBg: isDark ? const Color(0xFF0C4A6E) : const Color(0xFFE0F2FE),
            label: 'Explore',
            subtitle: 'Campus & Assets',
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => LocationAssetBrowserScreen(
                    userId: _effectiveReporterId,
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildQuickActionTile(
            icon: Icons.edit_note_rounded,
            iconColor:
            isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
            iconBg: ReportingTheme.warningBg,
            label: 'Drafts',
            subtitle: '${provider.draftCount} saved',
            badgeCount: provider.draftCount,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DraftsScreen(userId: _effectiveReporterId),
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _buildQuickActionTile(
            icon: Icons.campaign_rounded,
            iconColor: ReportingTheme.primary,
            iconBg: ReportingTheme.primarySoft,
            label: 'Updates',
            subtitle: '$updatesCount notice(s)',
            badgeCount: updatesCount,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AnnouncementsEventsScreen(
                    userId: _effectiveReporterId,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActionTile({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String label,
    required String subtitle,
    int badgeCount = 0,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: ReportingUi.cardDecoration(radius: 16),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, size: 18, color: iconColor),
                    ),
                    const Spacer(),
                    if (badgeCount > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: iconColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$badgeCount',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: iconColor,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: ReportingTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: ReportingTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLatestAnnouncementStrip(
      BuildContext context,
      ReportingProvider provider,
      ) {
    final latest = provider.announcements.first;

    return Container(
      decoration: ReportingUi.cardDecoration(
        color: ReportingTheme.primarySoft,
        borderColor: ReportingTheme.primary.withValues(alpha: 0.28),
        radius: 14,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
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
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  Icons.notifications_active_outlined,
                  size: 18,
                  color: ReportingTheme.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Latest: ${latest.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: ReportingTheme.primaryDark,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: ReportingTheme.primary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _selectedFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      showCheckmark: false,
      selectedColor: ReportingTheme.buttonPrimary,
      backgroundColor: ReportingTheme.surface,
      side: BorderSide(
        color: isSelected
            ? ReportingTheme.buttonPrimary
            : ReportingTheme.border,
      ),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: isSelected ? Colors.white : ReportingTheme.textSecondary,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
    final statusColor = ReportingUi.statusColor(report.currentStatus);
    final formattedDate =
    DateFormat('dd MMM yyyy, HH:mm').format(report.reportedAt.toLocal());
    final isUnsynced = report.syncStatus != 'synced';
    final locationDisplay = provider.resolveLocationPath(
      report.locationId,
      fallbackName: report.locationName,
    );

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: ReportingUi.cardDecoration(radius: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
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
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(width: 4, color: statusColor),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: ReportingTheme.background,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  report.reportCode,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: ReportingTheme.textSecondary,
                                    letterSpacing: 0.3,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              if (isUnsynced) ...[
                                ReportingUi.pendingSyncBadge(),
                                const SizedBox(width: 6),
                              ],
                              ReportingUi.statusBadge(report.currentStatus),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            report.title,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: ReportingTheme.textPrimary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                size: 15,
                                color: ReportingTheme.textSecondary,
                              ),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  locationDisplay,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: ReportingTheme.textSecondary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              if (report.categoryName != null) ...[
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: ReportingTheme.primarySoft,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    report.categoryName!,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: ReportingTheme.primary,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                              ],
                              Icon(
                                isUnsynced
                                    ? Icons.schedule_rounded
                                    : Icons.check_circle_outline_rounded,
                                size: 13,
                                color: ReportingTheme.textSecondary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isUnsynced
                                    ? 'Saved $formattedDate'
                                    : formattedDate,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: ReportingTheme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}