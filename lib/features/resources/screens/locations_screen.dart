import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/resources/models/location.dart';
import 'package:tarfix/features/resources/providers/location_provider.dart';

const _navy = Color(0xFF1B3A6B);
const _background = Color(0xFFF4F6FA);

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
        backgroundColor: _background,
        appBar: AppBar(
          title: const Text('Locations'),
          backgroundColor: _navy,
          foregroundColor: Colors.white,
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
                backgroundColor: _navy,
                foregroundColor: Colors.white,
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
              child: const Text('Campus',
                  style: TextStyle(
                      color: _navy,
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
                    style: const TextStyle(
                        color: _navy, fontWeight: FontWeight.w600)),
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
              Text(provider.error!, textAlign: TextAlign.center),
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
          ? ListView(children: [
              const SizedBox(height: 120),
              Center(
                child: Text(provider.childType == null
                    ? 'Rooms have no sub-locations'
                    : 'Nothing here yet'),
              ),
            ])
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
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Icon(_icon(l.type), color: inactive ? Colors.grey : _navy),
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
    final controller = TextEditingController(text: initial);
    final provider = context.read<LocationProvider>();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              final ok = await onSubmit(name);
              if (!ctx.mounted) return;
              if (ok) {
                Navigator.of(ctx).pop();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text(provider.error ?? 'Could not save')));
              }
            },
            child: Text(confirm),
          ),
        ],
      ),
    );
    controller.dispose();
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
