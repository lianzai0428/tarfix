import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/resources/models/maintenance_event.dart';
import 'package:tarfix/features/resources/providers/event_provider.dart';
import 'package:tarfix/features/resources/screens/event_details_screen.dart';
import 'package:tarfix/features/resources/screens/event_form_screen.dart';

const _navy = Color(0xFF1B3A6B);
const _background = Color(0xFFF4F6FA);

/// (text colour, background colour) for an event status chip.
(Color, Color) eventStatusColors(String status) {
  switch (status) {
    case 'ongoing':
      return (const Color(0xFF1E6B45), const Color(0xFFE3F4EA));
    case 'ended':
      return (const Color(0xFF4A5A75), const Color(0xFFE8ECF3));
    case 'cancelled':
      return (const Color(0xFF9B2C2C), const Color(0xFFFBE4E4));
    default: // scheduled
      return (const Color(0xFF1B4F9C), const Color(0xFFE1ECFB));
  }
}

String eventStatusLabel(String status) =>
    status.isEmpty ? status : status[0].toUpperCase() + status.substring(1);

/// Admin screen: browse maintenance events, filter by status, create new ones.
class EventsListScreen extends StatelessWidget {
  final EventProvider? provider;

  const EventsListScreen({super.key, this.provider});

  @override
  Widget build(BuildContext context) {
    const view = _EventsListView();
    if (provider != null) {
      return ChangeNotifierProvider<EventProvider>.value(
        value: provider!,
        child: view,
      );
    }
    return ChangeNotifierProvider<EventProvider>(
      create: (_) => EventProvider()..load(),
      child: view,
    );
  }
}

class _EventsListView extends StatelessWidget {
  const _EventsListView();

  static const _filters = <String?, String>{
    null: 'All',
    'scheduled': 'Scheduled',
    'ongoing': 'Ongoing',
    'ended': 'Ended',
    'cancelled': 'Cancelled',
  };

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EventProvider>();
    final events = provider.events;

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Maintenance Events'),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ChangeNotifierProvider<EventProvider>.value(
            value: provider,
            child: const EventFormScreen(),
          ),
        )),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Create Event'),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              children: [
                for (final entry in _filters.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(entry.value),
                      selected: provider.statusFilter == entry.key,
                      onSelected: (_) => provider.setStatusFilter(entry.key),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(child: _body(context, provider, events)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context, EventProvider provider,
      List<MaintenanceEvent> events) {
    if (provider.isLoading && events.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (provider.error != null && events.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(provider.error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: provider.load, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: provider.load,
      child: events.isEmpty
          ? ListView(children: const [
              SizedBox(height: 120),
              Center(child: Text('No events found')),
            ])
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              itemCount: events.length,
              itemBuilder: (context, i) => _card(context, provider, events[i]),
            ),
    );
  }

  Widget _card(BuildContext context, EventProvider provider, MaintenanceEvent e) {
    final status = e.effectiveStatus();
    final colors = eventStatusColors(status);
    final fmt = DateFormat('d MMM, h:mm a');

    return Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ChangeNotifierProvider<EventProvider>.value(
            value: provider,
            child: EventDetailsScreen(eventId: e.id),
          ),
        )),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(e.title,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text('${e.category} · ${provider.locationName(e.locationId)}',
                  style: const TextStyle(color: Color(0xFF4A5A75))),
              const SizedBox(height: 2),
              Text('${fmt.format(e.startAt)} to ${fmt.format(e.endAt)}',
                  style: const TextStyle(color: Color(0xFF4A5A75), fontSize: 13)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.$2,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  eventStatusLabel(status),
                  style: TextStyle(
                    color: colors.$1,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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
