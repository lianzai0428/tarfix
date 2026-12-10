import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';

// Form screen for creating, editing a pending report, or resuming a local draft.
class CreateReportScreen extends StatefulWidget {
  final String reporterId;
  final ReportDraft? initialDraft;
  final MaintenanceReport? editingReport;
  final String? initialLocationId;
  final String? initialAssetId;

  const CreateReportScreen({
    super.key,
    required this.reporterId,
    this.initialDraft,
    this.editingReport,
    this.initialLocationId,
    this.initialAssetId,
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

  // Cascading location hierarchy state: Building -> Floor -> Room
  String? _selectedBuildingId;
  String? _selectedFloorId;
  String? _selectedRoomId;

  String? _selectedAssetId;
  bool _hasUnsavedChanges = false;

  bool get _isEditMode => widget.editingReport != null;

  String? get _effectiveLocationId =>
      _selectedRoomId ?? _selectedFloorId ?? _selectedBuildingId;

  @override
  void initState() {
    super.initState();

    String? seedLocationId;
    if (widget.editingReport != null) {
      final report = widget.editingReport!;
      _selectedCategoryId = report.issueCategoryId;
      seedLocationId = report.locationId;
      _selectedAssetId = report.assetId;
      _titleController.text = report.title;
      _descriptionController.text = report.description;
    } else if (widget.initialDraft != null) {
      final draft = widget.initialDraft!;
      _draftId = draft.draftId;
      _selectedCategoryId = draft.issueCategoryId;
      seedLocationId = draft.locationId;
      _selectedAssetId = draft.assetId;
      _titleController.text = draft.title;
      _descriptionController.text = draft.description;
    } else {
      seedLocationId = widget.initialLocationId;
      _selectedAssetId = widget.initialAssetId;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<ReportingProvider>();
      if (seedLocationId != null && seedLocationId.isNotEmpty) {
        final resolved = provider.resolveLocationHierarchy(seedLocationId);
        setState(() {
          _selectedBuildingId = resolved.buildingId;
          _selectedFloorId = resolved.floorId;
          _selectedRoomId = resolved.roomId;
        });
        provider.loadAssetsForLocation(
          seedLocationId,
          userId: widget.reporterId,
        );
      } else {
        provider.loadAssetsForLocation(null);
      }
    });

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
          _effectiveLocationId != null;

  Future<bool> _handleSaveDraft({bool closeAfterSave = false}) async {
    if (_isEditMode) return false;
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
      locationId: _effectiveLocationId,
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
          content: Text(
            _isEditMode
                ? 'You have unsaved edits to this report. Discard changes before leaving?'
                : 'You have unsaved report details. Save as a local draft or discard before leaving?',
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
            if (!_isEditMode)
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

  Future<void> _openAssetSearchSheet(List<AssetItem> assets) async {
    String query = '';

    final chosen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => _withMaterialLocalizations(
        StatefulBuilder(
          builder: (context, setSheetState) {
            final q = query.trim().toLowerCase();
            final filtered = assets.where((a) {
              if (q.isEmpty) return true;
              return a.assetName.toLowerCase().contains(q) ||
                  a.assetCode.toLowerCase().contains(q);
            }).toList();

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  right: 16,
                  top: 16,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                ),
                child: SizedBox(
                  height: MediaQuery.of(context).size.height * 0.55,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Select Affected Asset',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        decoration: const InputDecoration(
                          hintText: 'Search asset by code or name...',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onChanged: (val) {
                          setSheetState(() {
                            query = val;
                          });
                        },
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: ListView(
                          children: [
                            ListTile(
                              leading: const Icon(Icons.block),
                              title: const Text(
                                'None / General Facility Issue',
                              ),
                              selected: _selectedAssetId == null,
                              onTap: () => Navigator.of(sheetContext).pop(''),
                            ),
                            const Divider(height: 1),
                            if (filtered.isEmpty)
                              const Padding(
                                padding: EdgeInsets.all(24),
                                child: Center(
                                  child: Text('No matching assets at this location.'),
                                ),
                              )
                            else
                              ...filtered.map(
                                    (asset) => ListTile(
                                  leading:
                                  const Icon(Icons.devices_other_outlined),
                                  title: Text(asset.assetName),
                                  subtitle: Text(
                                    '${asset.assetCode} • Condition: ${asset.condition}',
                                  ),
                                  selected: _selectedAssetId == asset.assetId,
                                  onTap: () => Navigator.of(sheetContext)
                                      .pop(asset.assetId),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );

    if (chosen == null || !mounted) return;
    setState(() {
      _selectedAssetId = chosen.isEmpty ? null : chosen;
      _hasUnsavedChanges = true;
    });
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    final locationId = _effectiveLocationId;
    if (_selectedCategoryId == null || locationId == null) return;

    final provider = context.read<ReportingProvider>();

    if (_isEditMode) {
      final updated = await provider.updatePendingReport(
        existingReport: widget.editingReport!,
        userId: widget.reporterId,
        locationId: locationId,
        assetId: _selectedAssetId,
        issueCategoryId: _selectedCategoryId!,
        title: _titleController.text,
        description: _descriptionController.text,
      );

      if (!mounted) return;

      if (updated != null) {
        setState(() {
          _hasUnsavedChanges = false;
        });
        final isSynced = updated.syncStatus == 'synced';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isSynced
                  ? 'Report updated (${updated.reportCode}).'
                  : 'Offline: Edits saved locally (Pending Sync).',
            ),
            backgroundColor: isSynced ? null : Colors.amber.shade900,
          ),
        );
        Navigator.of(context).pop();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(provider.errorMessage ?? 'Failed to update report.'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
      return;
    }

    final created = await provider.submitReport(
      reporterId: widget.reporterId,
      locationId: locationId,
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

    final buildings = provider.getBuildingLocations();
    final validBuildingId =
    buildings.any((b) => b.locationId == _selectedBuildingId)
        ? _selectedBuildingId
        : null;

    final floors = validBuildingId == null
        ? <LocationItem>[]
        : provider.getFloorLocations(validBuildingId);
    final validFloorId = floors.any((f) => f.locationId == _selectedFloorId)
        ? _selectedFloorId
        : null;

    final roomParentId =
    floors.isNotEmpty ? validFloorId : validBuildingId;
    final rooms = roomParentId == null
        ? <LocationItem>[]
        : provider.getRoomLocations(roomParentId);
    final validRoomId = rooms.any((r) => r.locationId == _selectedRoomId)
        ? _selectedRoomId
        : null;

    final effectiveLocationId =
        validRoomId ?? validFloorId ?? validBuildingId;

    AssetItem? selectedAsset;
    for (final a in provider.locationAssets) {
      if (a.assetId == _selectedAssetId) {
        selectedAsset = a;
        break;
      }
    }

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
              _isEditMode
                  ? 'Edit Maintenance Report'
                  : (_draftId != null
                  ? 'Edit Report Draft'
                  : 'Submit Maintenance Report'),
            ),
            actions: [
              if (!_isEditMode)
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

                // Level 1: Building (Mandatory)
                DropdownButtonFormField<String>(
                  key: ValueKey('bldg_$validBuildingId'),
                  initialValue: validBuildingId,
                  decoration: const InputDecoration(
                    labelText: 'Building / Primary Location *',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.apartment_outlined),
                  ),
                  items: buildings
                      .map(
                        (loc) => DropdownMenuItem<String>(
                      value: loc.locationId,
                      child: Text('${loc.name} (${loc.locationType})'),
                    ),
                  )
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      _selectedBuildingId = value;
                      _selectedFloorId = null;
                      _selectedRoomId = null;
                      _selectedAssetId = null;
                      _hasUnsavedChanges = true;
                    });
                    provider.loadAssetsForLocation(
                      value,
                      userId: widget.reporterId,
                    );
                  },
                  validator: (value) =>
                  value == null ? 'Please select a building' : null,
                ),

                // Level 2: Floor (Shown dynamically when building has floors)
                if (floors.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    key: ValueKey('floor_${validBuildingId}_$validFloorId'),
                    initialValue: validFloorId,
                    decoration: const InputDecoration(
                      labelText: 'Floor (Optional)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.layers_outlined),
                    ),
                    items: [
                      const DropdownMenuItem<String>(
                        value: null,
                        child: Text('General Building Area'),
                      ),
                      ...floors.map(
                            (loc) => DropdownMenuItem<String>(
                          value: loc.locationId,
                          child: Text(loc.name),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _selectedFloorId = value;
                        _selectedRoomId = null;
                        _selectedAssetId = null;
                        _hasUnsavedChanges = true;
                      });
                      provider.loadAssetsForLocation(
                        value ?? validBuildingId,
                        userId: widget.reporterId,
                      );
                    },
                  ),
                ],

                // Level 3: Room (Shown dynamically when selected floor/building has rooms)
                if (rooms.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String>(
                    key: ValueKey('room_${roomParentId}_$validRoomId'),
                    initialValue: validRoomId,
                    decoration: const InputDecoration(
                      labelText: 'Room (Optional)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.meeting_room_outlined),
                    ),
                    items: [
                      const DropdownMenuItem<String>(
                        value: null,
                        child: Text('Corridor / Shared Floor Area'),
                      ),
                      ...rooms.map(
                            (loc) => DropdownMenuItem<String>(
                          value: loc.locationId,
                          child: Text(loc.name),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() {
                        _selectedRoomId = value;
                        _selectedAssetId = null;
                        _hasUnsavedChanges = true;
                      });
                      provider.loadAssetsForLocation(
                        value ?? validFloorId ?? validBuildingId,
                        userId: widget.reporterId,
                      );
                    },
                  ),
                ],

                const SizedBox(height: 16),

                // Searchable Asset Picker
                InkWell(
                  borderRadius: BorderRadius.circular(4),
                  onTap: effectiveLocationId == null
                      ? null
                      : () => _openAssetSearchSheet(provider.locationAssets),
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Affected Asset (Optional)',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.devices_other_outlined),
                      suffixIcon: _selectedAssetId != null
                          ? IconButton(
                        tooltip: 'Clear Asset',
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          setState(() {
                            _selectedAssetId = null;
                            _hasUnsavedChanges = true;
                          });
                        },
                      )
                          : const Icon(Icons.search),
                      helperText: effectiveLocationId == null
                          ? 'Select a location first to search registered assets'
                          : (provider.locationAssets.isEmpty
                          ? 'No registered assets found at this location'
                          : 'Tap to search ${provider.locationAssets.length} asset(s) here'),
                    ),
                    child: Text(
                      selectedAsset != null
                          ? '${selectedAsset.assetCode} - ${selectedAsset.assetName}'
                          : 'None / General Facility Issue',
                      style: TextStyle(
                        color: effectiveLocationId == null
                            ? Colors.grey
                            : null,
                      ),
                    ),
                  ),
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
                        : Icon(_isEditMode ? Icons.check : Icons.send),
                    label: Text(
                      provider.isSubmitting
                          ? (_isEditMode ? 'Saving...' : 'Submitting...')
                          : (_isEditMode ? 'Save Changes' : 'Submit Report'),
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