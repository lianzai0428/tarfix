import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/resources/models/asset.dart';
import 'package:tarfix/features/resources/providers/asset_provider.dart';
import 'package:tarfix/features/resources/screens/asset_details_screen.dart';
import 'package:tarfix/features/resources/screens/asset_form_screen.dart';
import '../../reporting/widgets/reporting_ui.dart';

import 'category_management_screen.dart';



/// Admin screen: search, filter by category and browse assets.
/// Creates its own [AssetProvider] unless one is passed in (used by the preview).
class AssetsListScreen extends StatelessWidget {
  final AssetProvider? provider;
  final void Function(Asset asset)? onOpenAsset;
  final VoidCallback? onAddAsset;

  const AssetsListScreen({
    super.key,
    this.provider,
    this.onOpenAsset,
    this.onAddAsset,
  });

  @override
  Widget build(BuildContext context) {
    final view = _AssetsListView(onOpenAsset: onOpenAsset, onAddAsset: onAddAsset);
    if (provider != null) {
      return ChangeNotifierProvider<AssetProvider>.value(
        value: provider!,
        child: view,
      );
    }
    return ChangeNotifierProvider<AssetProvider>(
      create: (_) => AssetProvider()..load(),
      child: view,
    );
  }
}

class _AssetsListView extends StatelessWidget {
  final void Function(Asset asset)? onOpenAsset;
  final VoidCallback? onAddAsset;

  const _AssetsListView({this.onOpenAsset, this.onAddAsset});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetProvider>();
    final assets = provider.assets;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assets'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Category Management',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                  ChangeNotifierProvider<AssetProvider>.value(
                    value: provider,
                    child: const CategoryManagementScreen(),
                  ),
                ),
              );
              if (!context.mounted) return;
              await provider.load();
              if (!provider.categories.any(
                    (c) => c.id == provider.categoryFilter,
              )) {
                provider.setCategoryFilter(null);
              }
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: onAddAsset ?? () => _openForm(context, provider),
        icon: const Icon(Icons.add),
        label: const Text('Add Asset'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: provider.setSearch,
              decoration: InputDecoration(
                hintText: 'Search by name or code',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _categoryChip(provider, null, 'All'),
                for (final c in provider.categories)
                  _categoryChip(provider, c.id, c.name),
              ],
            ),
          ),
          Expanded(child: _body(context, provider, assets)),
        ],
      ),
    );
  }

  Widget _categoryChip(AssetProvider provider, String? id, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: provider.categoryFilter == id,
        onSelected: (_) => provider.setCategoryFilter(id),
      ),
    );
  }

  Widget _body(BuildContext context, AssetProvider provider, List<Asset> assets) {
    if (provider.isLoading && assets.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (provider.error != null && assets.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ReportingUi.errorBanner(context, provider.error!),
              const SizedBox(height: 12),
              FilledButton(onPressed: provider.load, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: provider.load,
      child: assets.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                ReportingUi.emptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'No assets found',
                  subtitle: 'No assets match your current filters.',
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              itemCount: assets.length,
              itemBuilder: (context, i) => _assetCard(context, provider, assets[i]),
            ),
    );
  }

  void _openForm(BuildContext context, AssetProvider provider, {Asset? asset}) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider<AssetProvider>.value(
        value: provider,
        child: AssetFormScreen(asset: asset),
      ),
    ));
  }

  void _openDetails(BuildContext context, AssetProvider provider, Asset asset) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider<AssetProvider>.value(
        value: provider,
        child: AssetDetailsScreen(assetId: asset.id),
      ),
    ));
  }

  Widget _assetCard(BuildContext context, AssetProvider provider, Asset asset) {
    return Card(
      color: Theme.of(context).cardColor,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => onOpenAsset != null
            ? onOpenAsset!(asset)
            : _openDetails(context, provider, asset),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                asset.name,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                '${asset.code} · ${provider.categoryName(asset.categoryId)}',
                  style: TextStyle(
                    color: ReportingTheme.textSecondary,
                  ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  ReportingUi.statusBadge(asset.lifecycleStatus),
                  ReportingUi.statusBadge(asset.condition),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
