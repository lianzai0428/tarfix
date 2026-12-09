import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';

// Form screen for submitting or saving a draft maintenance report (supports offline mode).
class CreateReportScreen extends StatefulWidget {
  final String reporterId;
  final ReportDraft? initialDraft;

  const CreateReportScreen({
    super.key,
    required this.reporterId,
    this.initialDraft,
  });

  @override
  State<CreateReportScreen> createState() => _CreateReportScreenState();
}

class _CreateReportScreenState extends State<CreateReportScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  String? _draftId;
  String? _selectedCategoryId;
  String? _selectedLocationId;
  String? _selectedAssetId;
  bool _hasUnsavedChanges = false;

  @override
  void initState() {
    super.initState();
    final draft = widget.initialDraft;
    if (draft != null) {
      _draftId = draft.draftId;
      _selectedCategoryId = draft.issueCategoryId;
      _selectedLocationId = draft.locationId;
      _selectedAssetId = draft.assetId;
      _titleController.text = draft.title;
      _descriptionController.text = draft.description;

      if (_selectedLocationId != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          context.read<ReportingProvider>().loadAssetsForLocation(
            _selectedLocationId,
            userId: widget.reporterId,
          );
        });
      }
    }

    _titleController.addListener(_markDirty);
    _descriptionController.addListener(_markDirty);
  }

  void _markDirty() {
    if (!_hasUnsavedChanges) {
      setState(() {
        _hasUnsavedChanges = true;
      });
    }
  }

  @override
  void dispose() {
    _titleController.removeListener(_markDirty);
    _descriptionController.removeListener(_markDirty);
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

  bool get _hasAnyInput =>
      _titleController.text.trim().isNotEmpty ||
          _descriptionController.text.trim().isNotEmpty ||
          _selectedCategoryId != null ||
          _selectedLocationId != null;

  Future<bool> _handleSaveDraft({bool closeAfterSave = false}) async {
    if (!_hasAnyInput) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nothing to save as a draft yet.')),
      );
      return false;
    }

    final provider = context.read<ReportingProvider>();
    final saved = await provider.saveDraft(
      draftId: _draftId,
      userId: widget.reporterId,
      locationId: _selectedLocationId,
      assetId: _selectedAssetId,
      issueCategoryId: _selectedCategoryId,
      title: _titleController.text,
      description: _descriptionController.text,
    );

    if (!mounted) return false;

    if (saved != null) {
      setState(() {
        _draftId = saved.draftId;
        _hasUnsavedChanges = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Draft saved locally.')),
      );
      if (closeAfterSave) {
        Navigator.of(context).pop();
      }
      return true;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(provider.errorMessage ?? 'Failed to save draft.'),
        backgroundColor: Colors.red.shade700,
      ),
    );
    return false;
  }

  Future<void> _confirmExit() async {
    if (!_hasUnsavedChanges || !_hasAnyInput) {
      Navigator.of(context).pop();
      return;
    }

    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _withMaterialLocalizations(
        AlertDialog(
          title: const Text('Unsaved Changes'),
          content: const Text(
            'You have unsaved report details. Save as a local draft or discard before leaving?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('stay'),
              child: const Text('Keep Editing'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('discard'),
              child: Text(
                'Discard',
                style: TextStyle(color: Colors.red.shade700),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop('draft'),
              child: const Text('Save Draft'),
            ),
          ],
        ),
      ),
    );

    if (!mounted) return;
    if (action == 'discard') {
      setState(() {
        _hasUnsavedChanges = false;
      });
      Navigator.of(context).pop();
    } else if (action == 'draft') {
      await _handleSaveDraft(closeAfterSave: true);
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategoryId == null || _selectedLocationId == null) return;

    final provider = context.read<ReportingProvider>();
    final created = await provider.submitReport(
      reporterId: widget.reporterId,
      locationId: _selectedLocationId!,
      assetId: _selectedAssetId,
      issueCategoryId: _selectedCategoryId!,
      title: _titleController.text,
      description: _descriptionController.text,
      draftId: _draftId,
    );

    if (!mounted) return;

    if (created != null) {
      setState(() {
        _hasUnsavedChanges = false;
      });
      final isSynced = created.syncStatus == 'synced';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isSynced
                ? 'Report submitted (${created.reportCode}).'
                : 'Offline: Saved locally (Pending Sync) as ${created.reportCode}.',
          ),
          backgroundColor: isSynced ? null : Colors.amber.shade900,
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

    final validCategoryId = provider.categories
        .any((c) => c.issueCategoryId == _selectedCategoryId)
        ? _selectedCategoryId
        : null;
    final validLocationId = provider.locations
        .any((l) => l.locationId == _selectedLocationId)
        ? _selectedLocationId
        : null;
    final validAssetId = provider.locationAssets
        .any((a) => a.assetId == _selectedAssetId)
        ? _selectedAssetId
        : null;

    return _withMaterialLocalizations(
      PopScope(
        canPop: !_hasUnsavedChanges || !_hasAnyInput,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          await _confirmExit();
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              _draftId != null
                  ? 'Edit Report Draft'
                  : 'Submit Maintenance Report',
            ),
            actions: [
              TextButton.icon(
                onPressed:
                provider.isSubmitting ? null : () => _handleSaveDraft(),
                icon: const Icon(Icons.save_outlined),
                label: const Text('Save Draft'),
              ),
            ],
          ),
          body: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<String>(
                  key: ValueKey('cat_$validCategoryId'),
                  initialValue: validCategoryId,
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
                      _hasUnsavedChanges = true;
                    });
                  },
                  validator: (value) =>
                  value == null ? 'Please select an issue category' : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: ValueKey('loc_$validLocationId'),
                  initialValue: validLocationId,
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
                      _hasUnsavedChanges = true;
                    });
                    provider.loadAssetsForLocation(
                      value,
                      userId: widget.reporterId,
                    );
                  },
                  validator: (value) =>
                  value == null ? 'Please select a location' : null,
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: ValueKey(
                    'asset_${validLocationId}_${provider.locationAssets.length}_$validAssetId',
                  ),
                  initialValue: validAssetId,
                  decoration: InputDecoration(
                    labelText: 'Affected Asset (Optional)',
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.devices_other_outlined),
                    helperText: validLocationId == null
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
                  onChanged: validLocationId == null
                      ? null
                      : (value) {
                    setState(() {
                      _selectedAssetId = value;
                      _hasUnsavedChanges = true;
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
                    hintText:
                    'Describe the problem, severity, and exact spot...',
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
      ),
    );
  }
}