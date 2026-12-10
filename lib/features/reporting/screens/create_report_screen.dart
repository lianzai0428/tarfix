import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/models/reporting_models.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';
import 'package:tarfix/features/reporting/widgets/reporting_ui.dart';

// Polished form screen for creating, editing a pending report, or resuming a local draft.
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

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    String? helper,
    IconData? prefixIcon,
    Widget? suffixIcon,
    bool alignLabelWithHint = false,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      helperText: helper,
      alignLabelWithHint: alignLabelWithHint,
      filled: true,
      fillColor: ReportingColors.background,
      prefixIcon: prefixIcon != null
          ? Icon(prefixIcon, size: 20, color: ReportingColors.primary)
          : null,
      suffixIcon: suffixIcon,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ReportingColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ReportingColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: ReportingColors.primary, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFDC2626)),
      ),
    );
  }

  Widget _buildSectionHeader(IconData icon, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: ReportingColors.primarySoft,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: ReportingColors.primary),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: ReportingColors.textPrimary,
            ),
          ),
        ],
      ),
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
        backgroundColor: const Color(0xFFDC2626),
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
      builder: (dialogContext) => ReportingUi.withLocalizations(
        AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Unsaved Changes',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          content: Text(
            _isEditMode
                ? 'You have unsaved edits to this report. Discard changes before leaving?'
                : 'You have unsaved report details. Save as a local draft or discard before leaving?',
            style: const TextStyle(color: ReportingColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('stay'),
              child: const Text('Keep Editing'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop('discard'),
              child: const Text(
                'Discard',
                style: TextStyle(color: Color(0xFFDC2626)),
              ),
            ),
            if (!_isEditMode)
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: ReportingColors.primary,
                ),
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
      backgroundColor: ReportingColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => ReportingUi.withLocalizations(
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
                  top: 10,
                  bottom: MediaQuery.of(context).viewInsets.bottom + 16,
                ),
                child: SizedBox(
                  height: MediaQuery.of(context).size.height * 0.58,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: ReportingColors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const Text(
                        'Select Affected Asset',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: ReportingColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        decoration: _fieldDecoration(
                          label: 'Search Asset',
                          hint: 'Search by asset code or name...',
                          prefixIcon: Icons.search_rounded,
                        ),
                        onChanged: (val) {
                          setSheetState(() {
                            query = val;
                          });
                        },
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: ListView(
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                color: _selectedAssetId == null
                                    ? ReportingColors.primarySoft
                                    : ReportingColors.background,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: ListTile(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                leading: const Icon(
                                  Icons.block_rounded,
                                  color: ReportingColors.textSecondary,
                                ),
                                title: const Text(
                                  'None / General Facility Issue',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                trailing: _selectedAssetId == null
                                    ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: ReportingColors.primary,
                                )
                                    : null,
                                onTap: () => Navigator.of(sheetContext).pop(''),
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (filtered.isEmpty)
                              ReportingUi.emptyState(
                                icon: Icons.devices_other_outlined,
                                title: 'No matching assets',
                                subtitle:
                                'Try a different keyword or select "None" for general facility issues.',
                              )
                            else
                              ...filtered.map((asset) {
                                final isSelected =
                                    _selectedAssetId == asset.assetId;
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  decoration: ReportingUi.cardDecoration(
                                    color: isSelected
                                        ? ReportingColors.primarySoft
                                        : ReportingColors.surface,
                                    borderColor: isSelected
                                        ? ReportingColors.primary
                                        : ReportingColors.border,
                                    radius: 12,
                                  ),
                                  child: ListTile(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    leading: Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: ReportingColors.primarySoft,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Icon(
                                        Icons.devices_other_outlined,
                                        size: 18,
                                        color: ReportingColors.primary,
                                      ),
                                    ),
                                    title: Text(
                                      asset.assetName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: ReportingColors.textPrimary,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${asset.assetCode} • Condition: ${ReportingUi.formatLabel(asset.condition)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: ReportingColors.textSecondary,
                                      ),
                                    ),
                                    trailing: isSelected
                                        ? const Icon(
                                      Icons.check_circle_rounded,
                                      color: ReportingColors.primary,
                                    )
                                        : null,
                                    onTap: () => Navigator.of(sheetContext)
                                        .pop(asset.assetId),
                                  ),
                                );
                              }),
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
            backgroundColor: isSynced ? null : const Color(0xFFB45309),
          ),
        );
        Navigator.of(context).pop();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(provider.errorMessage ?? 'Failed to update report.'),
            backgroundColor: const Color(0xFFDC2626),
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
          backgroundColor: isSynced ? null : const Color(0xFFB45309),
        ),
      );
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage ?? 'Failed to submit report.'),
          backgroundColor: const Color(0xFFDC2626),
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

    final roomParentId = floors.isNotEmpty ? validFloorId : validBuildingId;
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

    return ReportingUi.withLocalizations(
      PopScope(
        canPop: !_hasUnsavedChanges || !_hasAnyInput,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          await _confirmExit();
        },
        child: Scaffold(
          backgroundColor: ReportingColors.background,
          appBar: AppBar(
            backgroundColor: ReportingColors.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            title: Text(
              _isEditMode
                  ? 'Edit Report'
                  : (_draftId != null ? 'Edit Draft' : 'New Report'),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: ReportingColors.textPrimary,
              ),
            ),
            actions: [
              if (!_isEditMode)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: ReportingColors.primary,
                      backgroundColor: ReportingColors.primarySoft,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                    onPressed:
                    provider.isSubmitting ? null : () => _handleSaveDraft(),
                    icon: const Icon(Icons.save_outlined, size: 17),
                    label: const Text(
                      'Save Draft',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
            ],
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: ReportingColors.border),
            ),
          ),
          body: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Card 1: Location & Asset
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: ReportingUi.cardDecoration(radius: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionHeader(
                        Icons.location_on_outlined,
                        'LOCATION & ASSET',
                      ),
                      DropdownButtonFormField<String>(
                        key: ValueKey('bldg_$validBuildingId'),
                        initialValue: validBuildingId,
                        isExpanded: true,
                        decoration: _fieldDecoration(
                          label: 'Building / Primary Location *',
                          prefixIcon: Icons.apartment_outlined,
                        ),
                        items: buildings
                            .map(
                              (loc) => DropdownMenuItem<String>(
                            value: loc.locationId,
                            child: Text(
                              '${loc.name} (${ReportingUi.formatLabel(loc.locationType)})',
                              overflow: TextOverflow.ellipsis,
                            ),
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
                      if (floors.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          key: ValueKey('floor_${validBuildingId}_$validFloorId'),
                          initialValue: validFloorId,
                          isExpanded: true,
                          decoration: _fieldDecoration(
                            label: 'Floor (Optional)',
                            prefixIcon: Icons.layers_outlined,
                          ),
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text('General Building Area'),
                            ),
                            ...floors.map(
                                  (loc) => DropdownMenuItem<String>(
                                value: loc.locationId,
                                child: Text(
                                  loc.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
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
                      if (rooms.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        DropdownButtonFormField<String>(
                          key: ValueKey('room_${roomParentId}_$validRoomId'),
                          initialValue: validRoomId,
                          isExpanded: true,
                          decoration: _fieldDecoration(
                            label: 'Room (Optional)',
                            prefixIcon: Icons.meeting_room_outlined,
                          ),
                          items: [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text('Corridor / Shared Floor Area'),
                            ),
                            ...rooms.map(
                                  (loc) => DropdownMenuItem<String>(
                                value: loc.locationId,
                                child: Text(
                                  loc.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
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
                      const SizedBox(height: 14),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: effectiveLocationId == null
                            ? null
                            : () => _openAssetSearchSheet(
                          provider.locationAssets,
                        ),
                        child: InputDecorator(
                          decoration: _fieldDecoration(
                            label: 'Affected Asset (Optional)',
                            prefixIcon: Icons.devices_other_outlined,
                            helper: effectiveLocationId == null
                                ? 'Select a location first to search registered assets'
                                : (provider.locationAssets.isEmpty
                                ? 'No registered assets found at this location'
                                : 'Tap to search ${provider.locationAssets.length} asset(s) here'),
                            suffixIcon: _selectedAssetId != null
                                ? IconButton(
                              tooltip: 'Clear Asset',
                              icon: const Icon(Icons.clear_rounded),
                              onPressed: () {
                                setState(() {
                                  _selectedAssetId = null;
                                  _hasUnsavedChanges = true;
                                });
                              },
                            )
                                : const Icon(
                              Icons.search_rounded,
                              color: ReportingColors.textSecondary,
                            ),
                          ),
                          child: Text(
                            selectedAsset != null
                                ? '${selectedAsset.assetCode} -${selectedAsset.assetName}'
                                : 'None / General Facility Issue',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              color: effectiveLocationId == null
                                  ? ReportingColors.textSecondary
                                  : ReportingColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Card 2: Issue Details
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: ReportingUi.cardDecoration(radius: 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildSectionHeader(
                        Icons.report_problem_outlined,
                        'ISSUE DETAILS',
                      ),
                      DropdownButtonFormField<String>(
                        key: ValueKey('cat_$validCategoryId'),
                        initialValue: validCategoryId,
                        isExpanded: true,
                        decoration: _fieldDecoration(
                          label: 'Issue Category *',
                          prefixIcon: Icons.category_outlined,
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
                        validator: (value) => value == null
                            ? 'Please select an issue category'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _titleController,
                        decoration: _fieldDecoration(
                          label: 'Issue Title *',
                          hint: 'e.g., Air conditioner leaking water',
                          prefixIcon: Icons.title_rounded,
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
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _descriptionController,
                        decoration: _fieldDecoration(
                          label: 'Detailed Description *',
                          hint:
                          'Describe the problem, severity, and exact spot...',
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
                    ],
                  ),
                ),

                const SizedBox(height: 22),
                SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: ReportingColors.primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 1,
                    ),
                    onPressed: provider.isSubmitting ? null : _handleSubmit,
                    icon: provider.isSubmitting
                        ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                        : Icon(_isEditMode
                        ? Icons.check_rounded
                        : Icons.send_rounded),
                    label: Text(
                      provider.isSubmitting
                          ? (_isEditMode ? 'Saving...' : 'Submitting...')
                          : (_isEditMode ? 'Save Changes' : 'Submit Report'),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}