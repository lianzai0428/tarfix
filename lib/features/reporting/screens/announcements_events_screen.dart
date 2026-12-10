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
    switch (status.toLowerCase()) {
      case 'ongoing':
        return const Color(0xFFD97706);
      case 'scheduled':
        return const Color(0xFF2563EB);
      case 'ended':
        return const Color(0xFF4B5563);
      default:
        return const Color(0xFF64748B);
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
          backgroundColor: ReportingColors.background,
          appBar: AppBar(
            backgroundColor: ReportingColors.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            title: const Text(
              'Campus Updates',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: ReportingColors.textPrimary,
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Refresh Updates',
                icon: const Icon(
                  Icons.refresh_rounded,
                  color: ReportingColors.textPrimary,
                ),
                onPressed: provider.isLoading
                    ? null
                    : () => provider.loadCampusUpdates(widget.userId),
              ),
              const SizedBox(width: 4),
            ],
            bottom: TabBar(
              labelColor: ReportingColors.primary,
              unselectedLabelColor: ReportingColors.textSecondary,
              indicatorColor: ReportingColors.primary,
              indicatorWeight: 2.5,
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
      color: ReportingColors.primary,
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
                          color: ReportingColors.primarySoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          ReportingUi.formatLabel(item.category),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: ReportingColors.primary,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        dateFormat.format(item.publishedAt.toLocal()),
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: ReportingColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    item.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: ReportingColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    item.message,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 1.5,
                      color: ReportingColors.textSecondary,
                    ),
                  ),
                  if (linkedEvent != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: ReportingColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: ReportingColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.event_rounded,
                                size: 16,
                                color: ReportingColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Linked Event: ${linkedEvent.title}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                    color: ReportingColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Location: ${provider.resolveLocationPath(linkedEvent.locationId)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: ReportingColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Schedule: ${dateFormat.format(linkedEvent.startAt.toLocal())} -> ${dateFormat.format(linkedEvent.endAt.toLocal())}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: ReportingColors.textSecondary,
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
            color: ReportingColors.primary,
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
      selectedColor: ReportingColors.primary,
      backgroundColor: ReportingColors.surface,
      side: BorderSide(
        color: isSelected ? ReportingColors.primary : ReportingColors.border,
      ),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        color: isSelected ? Colors.white : ReportingColors.textSecondary,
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
                              color: ReportingColors.background,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              ReportingUi.formatLabel(event.eventCategory),
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: ReportingColors.textSecondary,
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
                              color: statusColor.withValues(alpha: 0.12),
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
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: ReportingColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 15,
                            color: ReportingColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              locationDisplay,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: ReportingColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          const Icon(
                            Icons.schedule_rounded,
                            size: 15,
                            color: ReportingColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              '${dateFormat.format(event.startAt.toLocal())}  ->  ${dateFormat.format(event.endAt.toLocal())}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: ReportingColors.textSecondary,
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