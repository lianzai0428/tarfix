import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/resources/providers/event_provider.dart';
import 'package:tarfix/features/resources/screens/events_list_screen.dart'
    show eventStatusColors, eventStatusLabel;

import '../../operations/screens/work_order_creation_screen.dart';
import '../../operations/screens/work_order_details_screen.dart';

const _navy = Color(0xFF1B3A6B);
const _background = Color(0xFFF4F6FA);

class EventDetailsScreen extends StatelessWidget {
  final String eventId;

  const EventDetailsScreen({super.key, required this.eventId});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EventProvider>();
    final event = provider.byId(eventId);

    if (event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Event')),
        body: const Center(child: Text('Event not found')),
      );
    }

    final status = event.effectiveStatus();
    final colors = eventStatusColors(status);
    final fmt = DateFormat('d MMM yyyy, h:mm a');
    final canCancel = status == 'scheduled' || status == 'ongoing';

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Event'),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(event.title,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: colors.$2,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(eventStatusLabel(status),
                        style: TextStyle(
                            color: colors.$1,
                            fontSize: 12,
                            fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(height: 16),
                  _row('Category', event.category),
                  _row('Location', provider.locationName(event.locationId)),
                  _row('Starts', fmt.format(event.startAt)),
                  _row('Ends', fmt.format(event.endAt)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: provider.workOrdersFor(event.id),
                builder: (context, snapshot) {
                  if (snapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }

                  if (snapshot.hasError) {
                    return const Text('Unable to retrieve WorkOrders');
                  }

                  final orders = snapshot.data ?? [];

                  final hasActiveOrder = orders.any((order) {
                    final status = order['status'];

                    return status != 'closed' &&
                        status != 'cancelled';
                  });

                  final canCreate =
                      (status == 'scheduled' ||
                          status == 'ongoing') &&
                          !hasActiveOrder;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Linked WorkOrders',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                        ),
                      ),

                      const SizedBox(height: 8),

                      if (orders.isEmpty)
                        const Text('No WorkOrder yet'),

                      for (final order in orders)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            order['work_order_code'] as String,
                          ),
                          subtitle: Text(
                            _label(order['status'] as String),
                          ),
                          trailing: const Icon(Icons.chevron_right),

                          onTap: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute( // push to m3 WO detail
                                builder: (_) => WorkOrderDetailsScreen(
                                  workOrderId:
                                  order['work_order_id'] as String,
                                ),
                              ),
                            );

                            if (context.mounted) {
                              await provider.load();
                            }
                          },
                        ),

                      if (canCreate) ...[
                        const SizedBox(height: 12),

                        FilledButton.icon(
                          icon: const Icon(Icons.add),
                          label: const Text('Create WorkOrder'),

                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    WorkOrderCreationScreen(
                                      eventId: event.id,
                                    ),
                              ),
                            );

                            if (context.mounted) {
                              await provider.load();
                            }
                          },
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (canCancel)
            OutlinedButton.icon(
              onPressed: () => _confirmCancel(context, provider, eventId),
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('Cancel event'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF9B2C2C),
                minimumSize: const Size.fromHeight(48),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 90,
              child: Text(label,
                  style: const TextStyle(color: Color(0xFF4A5A75))),
            ),
            Expanded(
              child: Text(value,
                  style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );

  String _label(String s) => s
      .split('_')
      .map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1))
      .join(' ');

  Future<void> _confirmCancel(
      BuildContext context, EventProvider provider, String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this event?'),
        content: const Text(
            'A cancelled event cannot be changed again. If it has an open '
            'work order, cancel the work order first.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep event')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Cancel event')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final done = await provider.cancel(id);
    if (!context.mounted) return;
    if (!done) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(provider.error ?? 'Could not cancel')));
    }
  }
}
