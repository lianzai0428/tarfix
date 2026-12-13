import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/asset_provider.dart';
import '../../reporting/widgets/reporting_ui.dart';

class CategoryManagementScreen extends StatefulWidget {
  const CategoryManagementScreen({super.key});

  @override
  State<CategoryManagementScreen> createState() =>
      _CategoryManagementScreenState();
}

class _CategoryManagementScreenState
    extends State<CategoryManagementScreen> {

  String _table = 'asset_categories';
  bool _busy = false;
  late Future<List<Map<String, dynamic>>> _items;

  bool get _isCampus => _table == 'campuses';
  String get _idColumn => switch (_table) {
    'asset_categories' => 'asset_category_id',
    'issue_categories' => 'issue_category_id',
    _ => 'campus_id',
  };
  String get _nameColumn => _isCampus ? 'campus_name' : 'name';
  String get _descriptionColumn => _isCampus ? 'address' : 'description';

  @override
  void initState() {
    super.initState();
    _items = context
        .read<AssetProvider>()
        .getReferenceItems(_table);
  }

  void _reload() {
    setState(() {
      _items = context
          .read<AssetProvider>()
          .getReferenceItems(_table);
    });
  }

  Future<void> _edit(
      [Map<String, dynamic>? item]
  ) async {
    final formKey = GlobalKey<FormState>();
    String name = item?[_nameColumn] as String? ?? '';
    String description = item?[_descriptionColumn] as String? ?? '';
    String status = item?['status'] as String? ?? 'active';
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item == null ? 'Add' : 'Edit'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  initialValue: name,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                  ),
                  onChanged: (v) => name = v,
                  validator: (v) =>
                  v == null || v.trim().isEmpty
                      ? 'Name is required'
                      : null,
                ),
                TextFormField(
                  initialValue: description,
                  decoration: InputDecoration(
                    labelText: _isCampus
                        ? 'Address'
                        : 'Description',
                  ),
                  onChanged: (v) => description = v,
                  maxLines: 3,
                ),
                if (_isCampus)
                  DropdownButtonFormField<String>(
                    initialValue: status,
                    decoration: const InputDecoration(
                      labelText: 'Status',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'active',
                        child: Text('Active'),
                      ),
                      DropdownMenuItem(
                        value: 'inactive',
                        child: Text('Inactive'),
                      ),
                    ],
                    onChanged: (v) => status = v!,
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) {
                return;
              }
              Navigator.pop(ctx, {
                _nameColumn: name.trim(),
                _descriptionColumn:
                description.trim().isEmpty
                    ? null
                    : description.trim(),
                if (_isCampus) 'status': status,
              });
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (data == null || !mounted) return;

    final provider = context.read<AssetProvider>();
    setState(() => _busy = true);

    try {
      await provider.saveReferenceItem(
        _table,
        _idColumn,
        item?[_idColumn] as String?,
        data,
      );
      if (mounted) _reload();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _delete(
      Map<String, dynamic> item,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm deletion'),
        content: Text(
          'Delete ${item[_nameColumn]}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final provider = context.read<AssetProvider>();
    setState(() => _busy = true);

    try {
      await provider.deleteReferenceItem(
        _table,
        _idColumn,
        item[_idColumn] as String,
      );

      if (mounted) _reload();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Delete failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Category Management'),
      ),
      floatingActionButton:
      FloatingActionButton.extended(
        onPressed: _busy ? null : () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Add'),
      ),

      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: DropdownButtonFormField<String>(
              initialValue: _table,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Manage',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'asset_categories',
                  child: Text('Asset Categories'),
                ),
                DropdownMenuItem(
                  value: 'issue_categories',
                  child: Text('Issue Categories'),
                ),
                DropdownMenuItem(
                  value: 'campuses',
                  child: Text('Campuses'),
                ),
              ],
              onChanged: _busy
                  ? null
                  : (value) {
                if (value == null) return;
                _table = value;
                _reload();
              },
            ),
          ),
          Expanded(
            child: FutureBuilder<
                List<Map<String, dynamic>>>(
              future: _items,
              builder: (context, snapshot) {
                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: ReportingUi.errorBanner(
                        context,
                        snapshot.error.toString(),
                      ),
                    ),
                  );
                }
                final items = snapshot.data ?? [];
                if (items.isEmpty) {
                  return SingleChildScrollView(
                    child: ReportingUi.emptyState(
                      icon: Icons.category_outlined,
                      title: 'No records found',
                      subtitle: 'Tap Add to create a new record.',
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(
                    16, 0, 16, 90,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final item = items[index];

                    return Card(
                      child: ListTile(
                        title: Text(
                          item[_nameColumn] as String,
                        ),
                        subtitle: Text(
                          _isCampus
                              ? '${item['address'] ?? ''}\n'
                              '${item['status']}'
                              : item['description']
                          as String? ??
                              '',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit),
                              onPressed: _busy
                                  ? null
                                  : () => _edit(item),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                              ),
                              onPressed: _busy
                                  ? null
                                  : () => _delete(item),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}