import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/resources/models/asset.dart';
import 'package:tarfix/features/resources/providers/asset_provider.dart';
import 'package:tarfix/features/resources/screens/asset_form_screen.dart';

const _navy = Color(0xFF1B3A6B);
const _background = Color(0xFFF4F6FA);

/// Admin view of one asset: details, edit and retire (soft delete).
class AssetDetailsScreen extends StatelessWidget {
  final String assetId;

  const AssetDetailsScreen({super.key, required this.assetId});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetProvider>();
    final asset = provider.byId(assetId);

    if (asset == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Asset')),
        body: const Center(child: Text('Asset not found')),
      );
    }

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: Text(asset.code),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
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
            color: Colors.white,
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
