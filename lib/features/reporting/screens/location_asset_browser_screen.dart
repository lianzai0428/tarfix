import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';
import 'package:tarfix/features/reporting/screens/create_report_screen.dart';

// Hierarchical campus location browser (Building -> Floor -> Room) and global asset search.
class LocationAssetBrowserScreen extends StatefulWidget {
  final String userId;

  const LocationAssetBrowserScreen({
    super.key,
    required this.userId,
  });

  @override
  State<LocationAssetBrowserScreen> createState() =>
      _LocationAssetBrowserScreenState();
}

class _LocationAssetBrowserScreenState
    extends State<LocationAssetBrowserScreen> {
  final List<LocationItem> _navigationStack = [];
  final TextEditingController _assetSearchController = TextEditingController();
  String _assetQuery = '';
  String _conditionFilter = 'all';

  @override
  void dispose() {
    _assetSearchController.dispose();
    super.dispose();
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

  IconData _locationIcon(String type) {
    switch (type.toLowerCase()) {
      case 'building':
        return Icons.apartment_outlined;
      case 'floor':
        return Icons.layers_outlined;
      case 'room':
        return Icons.meeting_room_outlined;
      default:
        return Icons.location_on_outlined;
    }
  }

  Color _conditionColor(String condition) {
    switch (condition.toLowerCase()) {
      case 'good':
        return Colors.green.shade700;
      case 'fair':
        return Colors.orange.shade700;
      case 'poor':
        return Colors.red.shade700;
      default:
        return Colors.blueGrey;
    }
  }

  void _openReportWithTarget({
    required String locationId,
    String? assetId,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CreateReportScreen(
          reporterId: widget.userId,
          initialLocationId: locationId,
          initialAssetId: assetId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportingProvider>();

    return _withMaterialLocalizations(
      DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Browse Locations & Assets'),
            actions: [
              IconButton(
                tooltip: 'Refresh Data',
                icon: const Icon(Icons.refresh),
                onPressed: provider.isLoading
                    ? null
                    : () => provider.refreshReports(widget.userId),
              ),
            ],
            bottom: const TabBar(
              tabs: [
                Tab(
                  icon: Icon(Icons.account_tree_outlined),
                  text: 'Locations',
                ),
                Tab(
                  icon: Icon(Icons.devices_other_outlined),
                  text: 'Assets',
                ),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              _buildLocationsTab(context, provider),
              _buildAssetsTab(context, provider),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocationsTab(BuildContext context, ReportingProvider provider) {
    final currentLocation =
    _navigationStack.isEmpty ? null : _navigationStack.last;
    final visibleLocations = currentLocation == null
        ? provider.getBuildingLocations()
        : provider.getChildLocations(currentLocation.locationId);

    final assetsHere = currentLocation == null
        ? <AssetItem>[]
        : provider.allAssets
        .where((a) => a.locationId == currentLocation.locationId)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Breadcrumb bar for Building -> Floor -> Room drill-down
        Container(
          width: double.infinity,
          color: Colors.grey.shade100,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ActionChip(
                  avatar: const Icon(Icons.domain, size: 16),
                  label: const Text('All Buildings'),
                  onPressed: _navigationStack.isEmpty
                      ? null
                      : () {
                    setState(() {
                      _navigationStack.clear();
                    });
                  },
                ),
                for (int i = 0; i < _navigationStack.length; i++) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(Icons.chevron_right, size: 18),
                  ),
                  ActionChip(
                    label: Text(_navigationStack[i].name),
                    onPressed: i == _navigationStack.length - 1
                        ? null
                        : () {
                      setState(() {
                        _navigationStack.removeRange(
                          i + 1,
                          _navigationStack.length,
                        );
                      });
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
        if (currentLocation != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: Card(
              color: Colors.deepPurple.shade50,
              child: ListTile(
                leading: Icon(_locationIcon(currentLocation.locationType)),
                title: Text(
                  currentLocation.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  'Level: ${_formatLabel(currentLocation.locationType)}',
                ),
                trailing: FilledButton.tonalIcon(
                  onPressed: () => _openReportWithTarget(
                    locationId: currentLocation.locationId,
                  ),
                  icon: const Icon(Icons.report_problem_outlined, size: 18),
                  label: const Text('Report'),
                ),
              ),
            ),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (visibleLocations.isNotEmpty) ...[
                Text(
                  currentLocation == null
                      ? 'Buildings'
                      : 'Sub-Locations (${visibleLocations.length})',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 6),
                ...visibleLocations.map((loc) {
                  final childCount =
                      provider.getChildLocations(loc.locationId).length;
                  final assetCount = provider.allAssets
                      .where((a) => a.locationId == loc.locationId)
                      .length;

                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      leading: Icon(_locationIcon(loc.locationType)),
                      title: Text(
                        loc.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${_formatLabel(loc.locationType)} • $childCount sub-area(s) • $assetCount asset(s)',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Report issue at ${loc.name}',
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: () => _openReportWithTarget(
                              locationId: loc.locationId,
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                      onTap: () {
                        setState(() {
                          _navigationStack.add(loc);
                        });
                      },
                    ),
                  );
                }),
              ] else if (currentLocation == null)
                const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: Center(
                    child: Text(
                      'No active campus locations cached yet.\nTap refresh when online.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              if (currentLocation != null) ...[
                const SizedBox(height: 12),
                Text(
                  'Registered Assets Here (${assetsHere.length})',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 6),
                if (assetsHere.isEmpty)
                  const Card(
                    child: ListTile(
                      leading: Icon(Icons.info_outline),
                      title: Text('No registered assets directly at this level.'),
                    ),
                  )
                else
                  ...assetsHere.map((asset) => _buildAssetCard(
                    context,
                    provider,
                    asset,
                    showLocation: false,
                  )),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAssetsTab(BuildContext context, ReportingProvider provider) {
    final query = _assetQuery.trim().toLowerCase();
    final filteredAssets = provider.allAssets.where((asset) {
      if (_conditionFilter != 'all' &&
          asset.condition.toLowerCase() != _conditionFilter) {
        return false;
      }
      if (query.isEmpty) return true;

      final locPath =
      provider.resolveLocationPath(asset.locationId).toLowerCase();
      return asset.assetName.toLowerCase().contains(query) ||
          asset.assetCode.toLowerCase().contains(query) ||
          locPath.contains(query);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: TextField(
            controller: _assetSearchController,
            decoration: InputDecoration(
              hintText: 'Search by asset code, name, or room...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _assetQuery.isNotEmpty
                  ? IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () {
                  _assetSearchController.clear();
                  setState(() {
                    _assetQuery = '';
                  });
                },
              )
                  : null,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (value) {
              setState(() {
                _assetQuery = value;
              });
            },
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: [
              _buildConditionChip('all', 'All Conditions'),
              const SizedBox(width: 8),
              _buildConditionChip('good', 'Good'),
              const SizedBox(width: 8),
              _buildConditionChip('fair', 'Fair'),
              const SizedBox(width: 8),
              _buildConditionChip('poor', 'Poor'),
            ],
          ),
        ),
        Expanded(
          child: filteredAssets.isEmpty
              ? const Center(
            child: Text(
              'No matching assets found.',
              textAlign: TextAlign.center,
            ),
          )
              : ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: filteredAssets.length,
            itemBuilder: (context, index) => _buildAssetCard(
              context,
              provider,
              filteredAssets[index],
              showLocation: true,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildConditionChip(String value, String label) {
    return FilterChip(
      label: Text(label),
      selected: _conditionFilter == value,
      onSelected: (_) {
        setState(() {
          _conditionFilter = value;
        });
      },
    );
  }

  Widget _buildAssetCard(
      BuildContext context,
      ReportingProvider provider,
      AssetItem asset, {
        required bool showLocation,
      }) {
    final condColor = _conditionColor(asset.condition);
    final locPath = provider.resolveLocationPath(asset.locationId);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  asset.assetCode,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade700,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: condColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    _formatLabel(asset.condition),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: condColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              asset.assetName,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (showLocation) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.location_on_outlined, size: 15),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      locPath,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Text(
                  'Status: ${_formatLabel(asset.lifecycleStatus)}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Colors.grey.shade600,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _openReportWithTarget(
                    locationId: asset.locationId,
                    assetId: asset.assetId,
                  ),
                  icon: const Icon(Icons.report_problem_outlined, size: 18),
                  label: const Text('Report Issue'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}