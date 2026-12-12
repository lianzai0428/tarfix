import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/resources/models/asset.dart';
import 'package:tarfix/features/resources/providers/asset_provider.dart';
import 'package:tarfix/features/resources/screens/asset_details_screen.dart';
import 'package:tarfix/features/resources/screens/asset_form_screen.dart';

import 'category_management_screen.dart';

const _navy = Color(0xFF1B3A6B);
const _background = Color(0xFFF4F6FA);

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
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Assets'),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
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
        backgroundColor: _navy,
        foregroundColor: Colors.white,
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
                fillColor: Colors.white,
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
      child: assets.isEmpty
          ? ListView(
              children: const [
                SizedBox(height: 120),
                Center(child: Text('No assets found')),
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
      color: Colors.white,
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
                style: const TextStyle(color: Color(0xFF4A5A75)),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _chip(_lifecycleLabel(asset.lifecycleStatus),
                      _lifecycleColors(asset.lifecycleStatus)),
                  _chip(_capitalise(asset.condition),
                      _conditionColors(asset.condition)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chip(String text, (Color, Color) colors) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: colors.$2,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: colors.$1,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  /// (text colour, background colour)
  (Color, Color) _lifecycleColors(String status) {
    switch (status) {
      case 'active':
        return (const Color(0xFF1E6B45), const Color(0xFFE3F4EA));
      case 'under_maintenance':
        return (const Color(0xFF7A4F00), const Color(0xFFFCEFD2));
      case 'retired':
        return (const Color(0xFF4A5A75), const Color(0xFFE8ECF3));
      default: // registered
        return (const Color(0xFF1B4F9C), const Color(0xFFE1ECFB));
    }
  }

  (Color, Color) _conditionColors(String condition) {
    switch (condition) {
      case 'good':
        return (const Color(0xFF1E6B45), const Color(0xFFE3F4EA));
      case 'fair':
        return (const Color(0xFF7A4F00), const Color(0xFFFCEFD2));
      default: // poor
        return (const Color(0xFF9B2C2C), const Color(0xFFFBE4E4));
    }
  }

  String _lifecycleLabel(String status) =>
      status.split('_').map(_capitalise).join(' ');

  String _capitalise(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
