import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';
import 'package:tarfix/features/reporting/screens/create_report_screen.dart';
import 'package:tarfix/features/reporting/widgets/reporting_ui.dart';

// Polished hierarchical campus location browser (Building -> Floor -> Room) and global asset search.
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

  IconData _locationIcon(String type) {
    switch (type.toLowerCase()) {
      case 'building':
        return Icons.apartment_rounded;
      case 'floor':
        return Icons.layers_rounded;
      case 'room':
        return Icons.meeting_room_rounded;
      default:
        return Icons.location_on_rounded;
    }
  }

  Color _conditionColor(String condition) {
    final isDark = ReportingAccessibility.instance.isDarkMode;
    switch (condition.toLowerCase()) {
      case 'good':
        return isDark ? const Color(0xFF34D399) : const Color(0xFF059669);
      case 'fair':
        return isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706);
      case 'poor':
        return isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);
      default:
        return isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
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

    return ReportingUi.withLocalizations(
      DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: ReportingTheme.background,
          appBar: AppBar(
            backgroundColor: ReportingTheme.surface,
            foregroundColor: ReportingTheme.textPrimary,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            title: Text(
              'Explore Campus',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: ReportingTheme.textPrimary,
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Refresh Data',
                icon: Icon(
                  Icons.refresh_rounded,
                  color: ReportingTheme.textPrimary,
                ),
                onPressed: provider.isLoading
                    ? null
                    : () => provider.refreshReports(widget.userId),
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
              tabs: const [
                Tab(
                  icon: Icon(Icons.account_tree_outlined, size: 20),
                  text: 'Locations',
                ),
                Tab(
                  icon: Icon(Icons.devices_other_outlined, size: 20),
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
        // Breadcrumb bar
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: ReportingTheme.surface,
            border: Border(
              bottom: BorderSide(color: ReportingTheme.border),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildBreadcrumbPill(
                  label: 'All Buildings',
                  icon: Icons.domain_rounded,
                  isActive: _navigationStack.isEmpty,
                  onTap: _navigationStack.isEmpty
                      ? null
                      : () {
                    setState(() {
                      _navigationStack.clear();
                    });
                  },
                ),
                for (int i = 0; i < _navigationStack.length; i++) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: ReportingTheme.textSecondary,
                    ),
                  ),
                  _buildBreadcrumbPill(
                    label: i == 0
                        ? '${provider.campusName(_navigationStack[i].campusId)} > ${_navigationStack[i].name}'
                        : _navigationStack[i].name,
                    isActive: i == _navigationStack.length - 1,
                    onTap: i == _navigationStack.length - 1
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
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: ReportingUi.cardDecoration(
                color: ReportingTheme.primarySoft,
                borderColor: ReportingTheme.primary.withValues(alpha: 0.35),
                radius: 16,
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: ReportingTheme.buttonPrimary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _locationIcon(currentLocation.locationType),
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          currentLocation.name,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: ReportingTheme.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Level: ${ReportingUi.formatLabel(currentLocation.locationType)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: ReportingTheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: ReportingTheme.buttonPrimary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () => _openReportWithTarget(
                      locationId: currentLocation.locationId,
                    ),
                    icon: const Icon(Icons.report_problem_outlined, size: 16),
                    label: const Text(
                      'Report',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),

        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (visibleLocations.isNotEmpty) ...[
                Text(
                  currentLocation == null
                      ? 'BUILDINGS (${visibleLocations.length})'
                      : 'SUB-LOCATIONS (${visibleLocations.length})',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: ReportingTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                ...visibleLocations.map((loc) {
                  final childCount =
                      provider.getChildLocations(loc.locationId).length;
                  final assetCount = provider.allAssets
                      .where((a) => a.locationId == loc.locationId)
                      .length;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    decoration: ReportingUi.cardDecoration(radius: 16),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () {
                          setState(() {
                            _navigationStack.add(loc);
                          });
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: ReportingTheme.primarySoft,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  _locationIcon(loc.locationType),
                                  color: ReportingTheme.primary,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      loc.locationType == 'building'
                                          ? '${provider.campusName(loc.campusId)} > ${loc.name}'
                                          : loc.name,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: ReportingTheme.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${ReportingUi.formatLabel(loc.locationType)} • $childCount sub-area(s) • $assetCount asset(s)',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: ReportingTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Report issue at ${loc.name}',
                                icon: Icon(
                                  Icons.add_circle_outline_rounded,
                                  color: ReportingTheme.primary,
                                ),
                                onPressed: () => _openReportWithTarget(
                                  locationId: loc.locationId,
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: ReportingTheme.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ] else if (currentLocation == null)
                ReportingUi.emptyState(
                  icon: Icons.apartment_rounded,
                  title: 'No campus locations cached',
                  subtitle:
                  'Tap refresh when online to load campus buildings and rooms.',
                ),
              if (currentLocation != null) ...[
                const SizedBox(height: 12),
                Text(
                  'REGISTERED ASSETS HERE (${assetsHere.length})',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: ReportingTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                if (assetsHere.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: ReportingUi.cardDecoration(radius: 14),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: ReportingTheme.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'No registered assets directly at this level.',
                            style: TextStyle(
                              fontSize: 13,
                              color: ReportingTheme.textSecondary,
                            ),
                          ),
                        ),
                      ],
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

  Widget _buildBreadcrumbPill({
    required String label,
    IconData? icon,
    required bool isActive,
    VoidCallback? onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isActive
              ? ReportingTheme.primarySoft
              : ReportingTheme.background,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isActive
                ? ReportingTheme.primary.withValues(alpha: 0.4)
                : ReportingTheme.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color: isActive
                    ? ReportingTheme.primary
                    : ReportingTheme.textSecondary,
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive
                    ? ReportingTheme.primary
                    : ReportingTheme.textSecondary,
              ),
            ),
          ],
        ),
      ),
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
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: TextField(
            controller: _assetSearchController,
            style: TextStyle(color: ReportingTheme.textPrimary),
            decoration: InputDecoration(
              hintText: 'Search by asset code, name, or room...',
              hintStyle: TextStyle(color: ReportingTheme.textSecondary),
              filled: true,
              fillColor: ReportingTheme.surface,
              prefixIcon: Icon(
                Icons.search_rounded,
                color: ReportingTheme.primary,
              ),
              suffixIcon: _assetQuery.isNotEmpty
                  ? IconButton(
                icon: Icon(
                  Icons.clear_rounded,
                  color: ReportingTheme.textSecondary,
                ),
                onPressed: () {
                  _assetSearchController.clear();
                  setState(() {
                    _assetQuery = '';
                  });
                },
              )
                  : null,
              contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: ReportingTheme.border,
                  width: ReportingTheme.borderWidth,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: ReportingTheme.border,
                  width: ReportingTheme.borderWidth,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: ReportingTheme.primary,
                  width: 1.6,
                ),
              ),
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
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
              ? Center(
            child: ReportingUi.emptyState(
              icon: Icons.devices_other_outlined,
              title: 'No matching assets found',
              subtitle:
              'Try adjusting your search keywords or condition filter.',
            ),
          )
              : ListView.builder(
            padding: const EdgeInsets.all(16),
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
    final isSelected = _conditionFilter == value;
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

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: ReportingUi.cardDecoration(radius: 16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(width: 4, color: condColor),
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
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              asset.assetCode,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: ReportingTheme.textSecondary,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: condColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              ReportingUi.formatLabel(asset.condition),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: condColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        asset.assetName,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: ReportingTheme.textPrimary,
                        ),
                      ),
                      if (showLocation) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.location_on_outlined,
                              size: 14,
                              color: ReportingTheme.textSecondary,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                locPath,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: ReportingTheme.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Text(
                            'Status: ${ReportingUi.formatLabel(asset.lifecycleStatus)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: ReportingTheme.textSecondary,
                            ),
                          ),
                          const Spacer(),
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: ReportingTheme.primary,
                              backgroundColor: ReportingTheme.primarySoft,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              minimumSize: const Size(0, 34),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () => _openReportWithTarget(
                              locationId: asset.locationId,
                              assetId: asset.assetId,
                            ),
                            icon: const Icon(
                              Icons.report_problem_outlined,
                              size: 16,
                            ),
                            label: const Text(
                              'Report Issue',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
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