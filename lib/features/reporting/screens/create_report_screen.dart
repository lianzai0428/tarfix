import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';

// Form screen for submitting a new maintenance report (supports offline mode).
class CreateReportScreen extends StatefulWidget {
  final String reporterId;

  const CreateReportScreen({
    super.key,
    required this.reporterId,
  });

  @override
  State<CreateReportScreen> createState() => _CreateReportScreenState();
}

class _CreateReportScreenState extends State<CreateReportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  String? _selectedCategoryId;
  String? _selectedLocationId;
  String? _selectedAssetId;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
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

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategoryId == null || _selectedLocationId == null) return;

    final provider = context.read<ReportingProvider>();
    final success = await provider.submitReport(
      reporterId: widget.reporterId,
      locationId: _selectedLocationId!,
      assetId: _selectedAssetId,
      issueCategoryId: _selectedCategoryId!,
      title: _titleController.text,
      description: _descriptionController.text,
    );

    if (!mounted) return;

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Maintenance report submitted successfully.'),
        ),
      );
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage ?? 'Failed to submit report.'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportingProvider>();

    return _withMaterialLocalizations(
      Scaffold(
        appBar: AppBar(
          title: const Text('Submit Maintenance Report'),
        ),
        body: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              DropdownButtonFormField<String>(
                initialValue: _selectedCategoryId,
                decoration: const InputDecoration(
                  labelText: 'Issue Category *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                items: provider.categories
                    .map(
                      (cat) => DropdownMenuItem<String>(
                    value: cat.issueCategoryId,
                    child: Text(cat.name),
                  ),
                )
                    .toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedCategoryId = value;
                  });
                },
                validator: (value) =>
                value == null ? 'Please select an issue category' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _selectedLocationId,
                decoration: const InputDecoration(
                  labelText: 'Location *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
                items: provider.locations
                    .map(
                      (loc) => DropdownMenuItem<String>(
                    value: loc.locationId,
                    child: Text('${loc.name} (${loc.locationType})'),
                  ),
                )
                    .toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedLocationId = value;
                    _selectedAssetId = null;
                  });
                  provider.loadAssetsForLocation(value);
                },
                validator: (value) =>
                value == null ? 'Please select a location' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                key: ValueKey(_selectedLocationId),
                initialValue: _selectedAssetId,
                decoration: InputDecoration(
                  labelText: 'Affected Asset (Optional)',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.devices_other_outlined),
                  helperText: _selectedLocationId == null
                      ? 'Select a location first to view available assets'
                      : (provider.locationAssets.isEmpty
                      ? 'No registered assets found at this location'
                      : null),
                ),
                items: [
                  const DropdownMenuItem<String>(
                    value: null,
                    child: Text('None / General Facility Issue'),
                  ),
                  ...provider.locationAssets.map(
                        (asset) => DropdownMenuItem<String>(
                      value: asset.assetId,
                      child: Text('${asset.assetCode} - ${asset.assetName}'),
                    ),
                  ),
                ],
                onChanged: _selectedLocationId == null
                    ? null
                    : (value) {
                  setState(() {
                    _selectedAssetId = value;
                  });
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Issue Title *',
                  hintText: 'e.g., Air conditioner leaking water',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.title),
                ),
                textInputAction: TextInputAction.next,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter a short issue title';
                  }
                  if (value.trim().length < 5) {
                    return 'Title must be at least 5 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Detailed Description *',
                  hintText: 'Describe the problem, severity, and exact spot...',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
                maxLines: 5,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please provide a detailed description';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: provider.isSubmitting ? null : _handleSubmit,
                  icon: provider.isSubmitting
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Icon(Icons.send),
                  label: Text(
                    provider.isSubmitting ? 'Submitting...' : 'Submit Report',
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