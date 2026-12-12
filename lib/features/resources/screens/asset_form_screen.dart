import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/resources/models/asset.dart';
import 'package:tarfix/features/resources/providers/asset_provider.dart';

const _navy = Color(0xFF1B3A6B);
const _background = Color(0xFFF4F6FA);

/// Add a new asset, or edit an existing one when [asset] is given.
/// The asset code is fixed after creation.
class AssetFormScreen extends StatefulWidget {
  final Asset? asset;

  const AssetFormScreen({super.key, this.asset});

  @override
  State<AssetFormScreen> createState() => _AssetFormScreenState();
}

class _AssetFormScreenState extends State<AssetFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _code;
  late final TextEditingController _name;
  String? _categoryId;
  String? _locationId;
  late String _condition;
  late String _lifecycle;
  bool _saving = false;

  bool get _isEdit => widget.asset != null;

  @override
  void initState() {
    super.initState();
    final a = widget.asset;
    _code = TextEditingController(text: a?.code ?? '');
    _name = TextEditingController(text: a?.name ?? '');
    _categoryId = a?.categoryId;
    _locationId = a?.locationId;
    _condition = a?.condition ?? 'good';
    _lifecycle = a?.lifecycleStatus ?? 'registered';
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _save(AssetProvider provider) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final ok = _isEdit
        ? await provider.update(widget.asset!.id, {
            'asset_name': _name.text.trim(),
            'asset_category_id': _categoryId,
            'location_id': _locationId,
            'condition': _condition,
            'lifecycle_status': _lifecycle,
          })
        : await provider.add(
            code: _code.text,
            name: _name.text,
            categoryId: _categoryId!,
            locationId: _locationId!,
            condition: _condition,
            lifecycleStatus: _lifecycle,
          );

    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      Navigator.of(context).pop();
    } else {
      final error = provider.error ?? 'Could not save';
      final message = error.toLowerCase().contains('duplicate')
          ? 'That asset code already exists'
          : error;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AssetProvider>();

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Asset' : 'Add Asset'),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _code,
              enabled: !_isEdit,
              decoration: const InputDecoration(
                labelText: 'Asset code',
                helperText: 'Unique, e.g. AC-B101-01. Cannot be changed later.',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Asset code is required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Asset name'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Asset name is required' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _categoryId,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                for (final c in provider.categories)
                  DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
              onChanged: (v) => setState(() => _categoryId = v),
              validator: (v) => v == null ? 'Choose a category' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _locationId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Location'),
              items: [
                for (final l in provider.locations)
                  DropdownMenuItem(
                      value: l.id, child: Text('${l.name} (${l.type})')),
              ],
              onChanged: (v) => setState(() => _locationId = v),
              validator: (v) => v == null ? 'Choose a location' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _condition,
              decoration: const InputDecoration(labelText: 'Condition'),
              items: const [
                DropdownMenuItem(value: 'good', child: Text('Good')),
                DropdownMenuItem(value: 'fair', child: Text('Fair')),
                DropdownMenuItem(value: 'poor', child: Text('Poor')),
              ],
              onChanged: (v) => setState(() => _condition = v ?? _condition),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _lifecycle,
              decoration: const InputDecoration(labelText: 'Lifecycle status'),
              items: const [
                DropdownMenuItem(value: 'registered', child: Text('Registered')),
                DropdownMenuItem(value: 'active', child: Text('Active')),
                DropdownMenuItem(
                    value: 'under_maintenance', child: Text('Under Maintenance')),
                DropdownMenuItem(value: 'retired', child: Text('Retired')),
              ],
              onChanged: (v) => setState(() => _lifecycle = v ?? _lifecycle),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : () => _save(provider),
              style: FilledButton.styleFrom(
                backgroundColor: _navy,
                minimumSize: const Size.fromHeight(48),
              ),
              child: _saving
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_isEdit ? 'Save changes' : 'Add asset'),
            ),
          ],
        ),
      ),
    );
  }
}
