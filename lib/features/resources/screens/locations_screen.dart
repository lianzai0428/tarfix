import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/resources/models/location.dart';
import 'package:tarfix/features/resources/providers/location_provider.dart';
import '../../reporting/widgets/reporting_ui.dart';


/// Admin screen: browse Campus > Building > Floor > Room, add, rename, (de)activate.
/// Creates its own [LocationProvider] unless one is passed in (used by the preview).
class LocationsScreen extends StatelessWidget {
  final LocationProvider? provider;

  const LocationsScreen({super.key, this.provider});

  @override
  Widget build(BuildContext context) {
    const view = _LocationsView();
    if (provider != null) {
      return ChangeNotifierProvider<LocationProvider>.value(
        value: provider!,
        child: view,
      );
    }
    return ChangeNotifierProvider<LocationProvider>(
      create: (_) => LocationProvider()..loadCampuses(),
      child: view,
    );
  }
}

class _LocationsView extends StatelessWidget {
  const _LocationsView();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LocationProvider>();
    final children = provider.children;
    final childType = provider.childType;

    return PopScope(
      // Back goes up one level first, and leaves the screen only at the top.
      canPop: provider.current == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) provider.goUp();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Locations'),
        ),
        floatingActionButton: childType == null
            ? null
            : FloatingActionButton.extended(
                onPressed: () => _showNameDialog(
                  context,
                  title: 'Add ${_label(childType)}',
                  confirm: 'Add',
                  onSubmit: provider.add,
                ),
                icon: const Icon(Icons.add),
                label: const Text('Add Location'),
              ),
        body: Column(
          children: [
            _header(provider),
            _breadcrumb(provider),
            Expanded(child: _body(context, provider, children)),
          ],
        ),
      ),
    );
  }

  Widget _header(LocationProvider provider) {
    if (provider.campuses.length > 1) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: DropdownButton(
          isExpanded: true,
          value: provider.selectedCampus,
          items: [
            for (final c in provider.campuses)
              DropdownMenuItem(value: c, child: Text(c.name)),
          ],
          onChanged: (c) {
            if (c != null) provider.selectCampus(c);
          },
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          provider.selectedCampus?.name ?? 'No campus',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  Widget _breadcrumb(LocationProvider provider) {
    final path = provider.breadcrumb;
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          Center(
            child: InkWell(
              onTap: () {
                while (provider.goUp()) {}
              },
              child: Text('Campus',
                  style: TextStyle(
                      color: ReportingTheme.primary,
                      fontWeight: FontWeight.w600,
                      decoration: TextDecoration.underline)),
            ),
          ),
          for (final l in path) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Center(child: Text('›')),
            ),
            Center(
              child: InkWell(
                onTap: () => provider.open(l),
                child: Text(l.name,
                    style: TextStyle(
                        color: ReportingTheme.primary, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _body(
      BuildContext context, LocationProvider provider, List<Location> children) {
    if (provider.isLoading && children.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (provider.error != null && children.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ReportingUi.errorBanner(context, provider.error!),
              const SizedBox(height: 12),
              FilledButton(onPressed: provider.refresh, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: provider.refresh,
      child: children.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                ReportingUi.emptyState(
                  icon: Icons.location_on_outlined,
                  title: provider.childType == null
                      ? 'No sub-locations'
                      : 'No locations yet',
                  subtitle: provider.childType == null
                      ? 'Rooms have no sub-locations.'
                      : 'Add a location to get started.',
                ),
              ],
            )
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              itemCount: children.length,
              itemBuilder: (context, i) => _tile(context, provider, children[i]),
            ),
    );
  }

  Widget _tile(BuildContext context, LocationProvider provider, Location l) {
    final inactive = l.status == 'inactive';
    return Card(
      color: Theme.of(context).cardColor,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Icon(
          _icon(l.type),
          color: inactive
              ? ReportingTheme.textSecondary
              : ReportingTheme.primary,
        ),
        title: Text(l.name,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                color: inactive ? Colors.grey : null)),
        subtitle: Text(inactive ? '${_label(l.type)} · Inactive' : _label(l.type)),
        onTap: l.type == 'room' ? null : () => provider.open(l),
        trailing: PopupMenuButton<String>(
          onSelected: (action) async {
            if (action == 'rename') {
              await _showNameDialog(
                context,
                title: 'Rename ${_label(l.type)}',
                confirm: 'Save',
                initial: l.name,
                onSubmit: (name) => provider.rename(l, name),
              );
            } else {
              final ok = await provider.setActive(l, inactive);
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(provider.error ?? 'Could not update')));
              }
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'rename', child: Text('Rename')),
            PopupMenuItem(
                value: 'status',
                child: Text(inactive ? 'Reactivate' : 'Deactivate')),
          ],
        ),
      ),
    );
  }

  Future<void> _showNameDialog(
      BuildContext context, {
        required String title,
        required String confirm,
        required Future<bool> Function(String name) onSubmit,
        String initial = '',
  }) async {
    String name = initial;
    final provider = context.read<LocationProvider>();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextFormField(
          initialValue: initial,
          autofocus: true,
          onChanged: (value) => name = value,
          decoration: const InputDecoration(
            labelText: 'Name',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              final trimmedName = name.trim();
              if (trimmedName.isEmpty) return;
              final ok = await onSubmit(trimmedName);
              if (!ctx.mounted) return;
              if (ok) {
                Navigator.of(ctx).pop();
              } else if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      provider.error ?? 'Could not save',
                    ),
                  ),
                );
              }
            },
            child: Text(confirm),
          ),
        ],
      ),
    );
  }

  IconData _icon(String type) {
    switch (type) {
      case 'building':
        return Icons.apartment;
      case 'floor':
        return Icons.layers;
      default:
        return Icons.meeting_room;
    }
  }

  String _label(String type) =>
      type.isEmpty ? type : type[0].toUpperCase() + type.substring(1);
}
