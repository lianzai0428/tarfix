import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';

// Read-only screen displaying campus announcements and scheduled maintenance events.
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

  String _formatLabel(String raw) {
    return raw
        .split('_')
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  Color _eventStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'ongoing':
        return Colors.orange.shade800;
      case 'scheduled':
        return Colors.blue.shade700;
      case 'ended':
        return Colors.grey.shade700;
      default:
        return Colors.blueGrey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportingProvider>();

    return _withMaterialLocalizations(
      DefaultTabController(
        length: 2,
        initialIndex: widget.initialTabIndex,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Campus Updates'),
            actions: [
              IconButton(
                tooltip: 'Refresh Updates',
                icon: const Icon(Icons.refresh),
                onPressed: provider.isLoading
                    ? null
                    : () => provider.loadCampusUpdates(widget.userId),
              ),
            ],
            bottom: TabBar(
              tabs: [
                Tab(
                  icon: const Icon(Icons.campaign_outlined),
                  text: 'Announcements (${provider.announcements.length})',
                ),
                Tab(
                  icon: const Icon(Icons.event_note_outlined),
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
      onRefresh: () => provider.loadCampusUpdates(widget.userId),
      child: provider.announcements.isEmpty
          ? ListView(
        children: const [
          SizedBox(height: 120),
          Center(
            child: Text(
              'No campus maintenance announcements yet.\nPull down to refresh when online.',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      )
          : ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: provider.announcements.length,
        itemBuilder: (context, index) {
          final item = provider.announcements[index];
          final linkedEvent = provider.findEventById(item.eventId);

          return Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: Padding(
              padding: const EdgeInsets.all(14),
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
                          color: Colors.deepPurple.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _formatLabel(item.category),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.deepPurple,
                          ),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        dateFormat.format(item.publishedAt.toLocal()),
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    item.title,
                    style:
                    Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(item.message),
                  if (linkedEvent != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.blueGrey.shade50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.event, size: 16),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Linked Event: ${linkedEvent.title}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Location: ${provider.resolveLocationPath(linkedEvent.locationId)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          Text(
                            'Schedule: ${dateFormat.format(linkedEvent.startAt.toLocal())} - ${dateFormat.format(linkedEvent.endAt.toLocal())}',
                            style: Theme.of(context).textTheme.bodySmall,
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
            onRefresh: () => provider.loadCampusUpdates(widget.userId),
            child: filteredEvents.isEmpty
                ? ListView(
              children: const [
                SizedBox(height: 120),
                Center(
                  child: Text(
                    'No scheduled maintenance events found.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            )
                : ListView.builder(
              padding: const EdgeInsets.all(12),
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
    return FilterChip(
      label: Text(label),
      selected: _eventStatusFilter == value,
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

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  _formatLabel(event.eventCategory),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade700,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _formatLabel(event.status),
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
              event.title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 16),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    locationDisplay,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.schedule, size: 16),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${dateFormat.format(event.startAt.toLocal())}  ->  ${dateFormat.format(event.endAt.toLocal())}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}