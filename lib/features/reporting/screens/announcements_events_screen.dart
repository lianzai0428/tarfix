import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';
import 'package:tarfix/features/reporting/widgets/reporting_ui.dart';

// Polished read-only screen displaying campus announcements and scheduled maintenance events.
class AnnouncementsEventsScreen extends StatefulWidget {
  final String userId;
  final int initialTabIndex;

  const AnnouncementsEventsScreen({
    super.key,
    required this.userId,
    this.initialTabIndex = 0,
  });

  @override
  State<AnnouncementsEventsScreen> createState() =>
      _AnnouncementsEventsScreenState();
}

class _AnnouncementsEventsScreenState extends State<AnnouncementsEventsScreen> {
  String _eventStatusFilter = 'all';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ReportingProvider>().loadCampusUpdates(widget.userId);
    });
  }

  Color _eventStatusColor(String status) {
    final isDark = ReportingAccessibility.instance.isDarkMode;
    switch (status.toLowerCase()) {
      case 'ongoing':
        return isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
      case 'scheduled':
        return isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB);
      case 'ended':
        return isDark ? const Color(0xFF9CA3AF) : const Color(0xFF4B5563);
      default:
        return isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportingProvider>();

    return ReportingUi.withLocalizations(
      DefaultTabController(
        length: 2,
        initialIndex: widget.initialTabIndex,
        child: Scaffold(
          backgroundColor: ReportingTheme.background,
          appBar: AppBar(
            backgroundColor: ReportingTheme.surface,
            foregroundColor: ReportingTheme.textPrimary,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            title: Text(
              'Campus Updates',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: ReportingTheme.textPrimary,
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Refresh Updates',
                icon: Icon(
                  Icons.refresh_rounded,
                  color: ReportingTheme.textPrimary,
                ),
                onPressed: provider.isLoading
                    ? null
                    : () => provider.loadCampusUpdates(widget.userId),
              ),
              const SizedBox(width: 4),
            ],
            bottom: TabBar(
              labelColor: ReportingTheme.primary,
              unselectedLabelColor: ReportingTheme.textSecondary,
              indicatorColor: ReportingTheme.primary,
              indicatorWeight: 2.5,
              dividerColor: ReportingTheme.border,
              labelStyle:
              const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              tabs: [
                Tab(
                  icon: const Icon(Icons.campaign_outlined, size: 20),
                  text: 'Announcements (${provider.announcements.length})',
                ),
                Tab(
                  icon: const Icon(Icons.event_note_outlined, size: 20),
                  text: 'Events (${provider.maintenanceEvents.length})',
                ),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              _buildAnnouncementsTab(context, provider),
              _buildEventsTab(context, provider),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAnnouncementsTab(
      BuildContext context,
      ReportingProvider provider,
      ) {
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');

    return RefreshIndicator(
      color: ReportingTheme.primary,
      onRefresh: () => provider.loadCampusUpdates(widget.userId),
      child: provider.announcements.isEmpty
          ? ListView(
        children: [
          const SizedBox(height: 70),
          ReportingUi.emptyState(
            icon: Icons.campaign_outlined,
            title: 'No announcements yet',
            subtitle:
            'Campus-wide maintenance notices published by Facility Admins will appear here.',
          ),
        ],
      )
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: provider.announcements.length,
        itemBuilder: (context, index) {
          final item = provider.announcements[index];
          final linkedEvent = provider.findEventById(item.eventId);

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: ReportingUi.cardDecoration(radius: 16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: ReportingTheme.primarySoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          ReportingUi.formatLabel(item.category),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: ReportingTheme.primary,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        dateFormat.format(item.publishedAt.toLocal()),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: ReportingTheme.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    item.title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ReportingTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.message,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      color: ReportingTheme.textSecondary,
                    ),
                  ),
                  if (linkedEvent != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: ReportingTheme.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: ReportingTheme.border,
                          width: ReportingTheme.borderWidth,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.event_rounded,
                                size: 16,
                                color: ReportingTheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Linked Event: ${linkedEvent.title}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: ReportingTheme.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Location: ${provider.resolveLocationPath(linkedEvent.locationId)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: ReportingTheme.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Schedule: ${dateFormat.format(linkedEvent.startAt.toLocal())} -> ${dateFormat.format(linkedEvent.endAt.toLocal())}',
                            style: TextStyle(
                              fontSize: 12,
                              color: ReportingTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEventsTab(BuildContext context, ReportingProvider provider) {
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');
    final filteredEvents = provider.maintenanceEvents.where((event) {
      if (_eventStatusFilter == 'all') return true;
      return event.status.toLowerCase() == _eventStatusFilter;
    }).toList();

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Row(
            children: [
              _buildEventFilterChip('all', 'All'),
              const SizedBox(width: 8),
              _buildEventFilterChip('ongoing', 'Ongoing'),
              const SizedBox(width: 8),
              _buildEventFilterChip('scheduled', 'Scheduled'),
              const SizedBox(width: 8),
              _buildEventFilterChip('ended', 'Ended'),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: ReportingTheme.primary,
            onRefresh: () => provider.loadCampusUpdates(widget.userId),
            child: filteredEvents.isEmpty
                ? ListView(
              children: [
                const SizedBox(height: 70),
                ReportingUi.emptyState(
                  icon: Icons.event_available_rounded,
                  title: 'No maintenance events found',
                  subtitle:
                  'Scheduled campus renovations and planned maintenance windows will appear here.',
                ),
              ],
            )
                : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: filteredEvents.length,
              itemBuilder: (context, index) {
                final event = filteredEvents[index];
                return _buildEventCard(
                  context,
                  provider,
                  event,
                  dateFormat,
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEventFilterChip(String value, String label) {
    final isSelected = _eventStatusFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      showCheckmark: false,
      selectedColor: ReportingTheme.buttonPrimary,
      backgroundColor: ReportingTheme.surface,
      side: BorderSide(
        color:
        isSelected ? ReportingTheme.buttonPrimary : ReportingTheme.border,
      ),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: isSelected ? Colors.white : ReportingTheme.textSecondary,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      onSelected: (_) {
        setState(() {
          _eventStatusFilter = value;
        });
      },
    );
  }

  Widget _buildEventCard(
      BuildContext context,
      ReportingProvider provider,
      MaintenanceEventItem event,
      DateFormat dateFormat,
      ) {
    final statusColor = _eventStatusColor(event.status);
    final locationDisplay = provider.resolveLocationPath(event.locationId);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: ReportingUi.cardDecoration(radius: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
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
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              ReportingUi.formatLabel(event.eventCategory),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: ReportingTheme.textSecondary,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: statusColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  ReportingUi.formatLabel(event.status),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: statusColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        event.title,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: ReportingTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 15,
                            color: ReportingTheme.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              locationDisplay,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: ReportingTheme.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 15,
                            color: ReportingTheme.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${dateFormat.format(event.startAt.toLocal())}  ->  ${dateFormat.format(event.endAt.toLocal())}',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: ReportingTheme.textSecondary,
                              ),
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
    );
  }
}