import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/resources/models/asset.dart';
import 'package:tarfix/features/resources/providers/asset_provider.dart';
import 'package:tarfix/features/resources/screens/asset_form_screen.dart';
import '../../reporting/widgets/reporting_ui.dart';


/// Admin view of one asset: details, edit and retire (soft delete).
class AssetDetailsScreen extends StatefulWidget {
  final String assetId;

  const AssetDetailsScreen({
    super.key,
    required this.assetId,
  });

  @override
  State<AssetDetailsScreen> createState() =>
      _AssetDetailsScreenState();
}

class _AssetDetailsScreenState
    extends State<AssetDetailsScreen> {

  late Future<List<Map<String, dynamic>>> _historyFuture;

  @override
  void initState() {
    super.initState();

    _historyFuture = context
        .read<AssetProvider>()
        .getMaintenanceHistory(widget.assetId);
  }

  void _refreshHistory() {
    setState(() {
      _historyFuture = context
          .read<AssetProvider>()
          .getMaintenanceHistory(widget.assetId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetProvider>();
    final asset = provider.byId(widget.assetId);

    if (asset == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Asset')),
        body: const Center(child: Text('Asset not found')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(asset.code),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: 'Edit',
            onPressed: asset.lifecycleStatus == 'retired'
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ChangeNotifierProvider<AssetProvider>.value(
                        value: provider,
                        child: AssetFormScreen(asset: asset),
                      ),
                    )),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: Theme.of(context).cardColor,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(asset.name,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 16),
                  _row('Asset code', asset.code),
                  _row('Category', provider.categoryName(asset.categoryId)),
                  _row('Location', provider.locationName(asset.locationId)),
                  _row('Lifecycle', _label(asset.lifecycleStatus)),
                  _row('Condition', _label(asset.condition)),
                  _row('Registered',
                      DateFormat('d MMM yyyy').format(asset.registeredAt.toLocal())),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              'Condition and lifecycle are set separately from reports. '
              'Closing a report or work order does not change them.',
              style: TextStyle(color: Color(0xFF4A5A75), fontSize: 13),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Maintenance History',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                onPressed: _refreshHistory,
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh maintenance history',
              ),
            ],
          ),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _historyFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState ==
                  ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }
              if (snapshot.hasError) {
                return const Text(
                  'Unable to load maintenance history.',
                );
              }
              final reports = snapshot.data ?? [];
              if (reports.isEmpty) {
                return const Text('No maintenance history yet.');
              }
              return Column(
                children: [
                  for (final report in reports)
                    Card(
                      child: ExpansionTile(
                        title: Text(report['title'] as String),
                        subtitle: Text(
                          '${report['report_code']} · '
                              '${_label(report['current_status'] as String)}',
                        ),
                        children: [
                          for (final order in
                          (report['work_orders'] as List))
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment:
                                CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${order['work_order_code']} · '
                                        '${_label(order['status'] as String)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),

                                  for (final record in
                                  (order['maintenance_records'] as List))
                                    ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        _label(record['outcome'] as String),
                                      ),
                                      subtitle: Text(
                                        'Findings: ${record['findings']}\n'
                                            'Cause: ${record['fault_cause'] ?? '-'}\n'
                                            'Action: ${record['action_taken']}\n'
                                            '${DateFormat('d MMM yyyy').format(
                                          DateTime.parse(
                                            record['recorded_at'] as String,
                                          ).toLocal(),
                                        )}',
                                      ),
                                    ),
                                ],
                              ),
                            ),

                          if ((report['work_orders'] as List).isEmpty)
                            const ListTile(
                              title: Text('No WorkOrder yet'),
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
          if (asset.lifecycleStatus != 'retired')
            OutlinedButton.icon(
              onPressed: () => _confirmRetire(context, provider, asset),
              icon: const Icon(Icons.archive_outlined),
              label: const Text('Retire asset'),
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
              width: 110,
              child: Text(label,
                style: TextStyle(
                  color: ReportingTheme.textSecondary,
                ),),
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

  Future<void> _confirmRetire(
      BuildContext context, AssetProvider provider, Asset asset) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Retire this asset?'),
        content: const Text(
            'It will be hidden from lists but its report history is kept. '
            'This cannot be undone from the app.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Retire')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final done = await provider.retire(asset.id);
    if (!context.mounted) return;
    if (done) {
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(provider.error ?? 'Failed')));
    }
  }
}
