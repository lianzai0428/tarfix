import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../reporting/widgets/reporting_ui.dart';
import '../models/technician_candidate.dart';
import '../repositories/assignment_assistance_repository.dart';
import '../providers/technician_provider.dart';
import '../providers/work_order_provider.dart';

class TechnicianAssignmentScreen extends StatefulWidget {
  const TechnicianAssignmentScreen({
    super.key,
    required this.workOrderId,
    this.isReassignment = false,
  });
  final String workOrderId;
  final bool isReassignment;

  @override
  State<TechnicianAssignmentScreen> createState() =>
      _TechnicianAssignmentScreenState();
}

class _TechnicianAssignmentScreenState extends State<TechnicianAssignmentScreen> {

  final _repository = AssignmentAssistanceRepository();
  late Future<List<TechnicianCandidate>> _candidates;
  String? _selectedId;
  String _mode = 'auto';
  final Set<String> _specializations = {};

  @override
  void initState() {
    super.initState();
    _candidates = _repository.fetchCandidates(widget.workOrderId);
  }

  @override
  Widget build(BuildContext context) {
    final orders = context.watch<WorkOrderProvider>();
    final technicians = context.watch<TechnicianProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isReassignment ? 'Reassign Technician' : 'Assign Technician'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            DropdownButton<String>(
              isExpanded: true,
              value: _mode,
              items: const [
                DropdownMenuItem(
                  value: 'auto',
                  child: Text('Automatic matching'),
                ),
                DropdownMenuItem(
                  value: 'manual',
                  child: Text('Manual specialization'),
                ),
                DropdownMenuItem(
                  value: 'ignore',
                  child: Text('Ignore specialization'),
                ),
              ],
              onChanged: orders.isSaving ? null : (value) {
                setState(() {
                  _mode = value!;
                  _selectedId = null;
                  _candidates = _repository.fetchCandidates(
                    widget.workOrderId,
                    preferredSpecializations: _mode == 'auto'
                        ? null
                        : _mode == 'ignore'
                          ? <String>{}
                          : Set<String>.of(_specializations),
                  );
                });
              },
            ),
            if (_mode == 'manual')
              Wrap(
                spacing: 8,
                children: [
                  for (final spec in technicians.specializations)
                    FilterChip(
                      label: Text(spec),
                      selected: _specializations.contains(spec),
                      onSelected: orders.isSaving ? null : (selected) {
                        setState(() {
                          if (selected) {
                            _specializations.add(spec);
                          } else {
                            _specializations.remove(spec);
                          }
                          _selectedId = null;
                          _candidates = _repository.fetchCandidates(
                            widget.workOrderId,
                            preferredSpecializations:
                            Set<String>.of(_specializations),
                          );
                        });
                      },
                    ),
                ],
              ),
            Expanded(
              child: FutureBuilder<List<TechnicianCandidate>>(
                future: _candidates,
                builder: (context, snapshot) {
                  if (snapshot.connectionState != ConnectionState.done) {
                    return const Center(
                      child: CircularProgressIndicator(),
                    );
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: ReportingUi.errorBanner(
                        context,
                        snapshot.error.toString(),
                      ),
                    );
                  }
                  final candidates = snapshot.data ?? [];
                  return Column(
                    children: [
                      Expanded(
                        child: ListView(
                          children: [
                            if (candidates.isEmpty)
                              ReportingUi.emptyState(
                                icon: Icons.engineering_outlined,
                                title: 'No suitable technicians',
                                subtitle: 'Try changing the assignment filters.',
                              ),
                            for (final candidate in candidates)
                              Card(
                                child: ListTile(
                                  title: Text(candidate.fullName),
                                  subtitle: Text(
                                    '${candidate.technician.specialization}\n'
                                        '${candidate.campusMatch ? "Same campus" : "Other campus"}\n'
                                        'Workload: ${candidate.workloadScore}',
                                  ),
                                  trailing: Icon(
                                    _selectedId ==
                                        candidate.technician.technicianId
                                        ? Icons.radio_button_checked
                                        : Icons.radio_button_unchecked,
                                  ),
                                  onTap: orders.isSaving ? null : () {
                                    setState(() {
                                      _selectedId =
                                          candidate.technician.technicianId;
                                    });
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                      FilledButton(
                        onPressed: _selectedId == null ||
                            orders.isSaving || orders.isLoading
                            ? null
                            : () async {
                          String reason = '';
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (dialogContext) => AlertDialog(
                              title: const Text('Confirm assignment?'),
                              content: widget.isReassignment
                                  ? TextField(
                                decoration: const InputDecoration(
                                  labelText: 'Reason',
                                ),
                                onChanged: (value) => reason = value,
                              )
                                  : const Text(
                                'Assign selected Technician?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(dialogContext, false),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.pop(dialogContext, true),
                                  child: const Text('Confirm'),
                                ),
                              ],
                            ),
                          );
                          if (confirmed != true || !mounted) return;
                          final success = widget.isReassignment
                              ? await orders.reassignTechnician(
                            workOrderId: widget.workOrderId,
                            technicianId: _selectedId!,
                            reason: reason,
                          )
                              : await orders.assignTechnician(
                            workOrderId: widget.workOrderId,
                            technicianId: _selectedId!,
                          );
                          if (!mounted) return;
                          ScaffoldMessenger.of(this.context)
                              .showSnackBar(
                            SnackBar(
                              content: Text(
                                orders.error ??
                                    (success ? 'Assignment successful' : 'Assignment failed'),
                              ),
                            ),
                          );
                          if (success) Navigator.pop(this.context);
                        },
                        child: ReportingUi.buttonContent(
                          loading: orders.isSaving,
                          label: 'Confirm assignment',
                          loadingLabel: 'Assigning...',
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}