import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../reporting/widgets/reporting_ui.dart';
import '../../../core/enums/employment_type.dart';
import '../models/technician.dart';
import '../providers/technician_provider.dart';
import '../repositories/technician_repository.dart';

class TechnicianFormScreen extends StatefulWidget {
  const TechnicianFormScreen({
    super.key,
    this.technician,
  });

  final Technician? technician;

  @override
  State<TechnicianFormScreen> createState() =>
      _TechnicianFormScreenState();
}


class _TechnicianFormScreenState extends State<TechnicianFormScreen> {

  final _formKey = GlobalKey<FormState>();
  final _repository = TechnicianRepository();

  String _email = '';
  String _specialization = '';
  String _contactInfo = '';
  String _companyName = '';

  EmploymentType _employmentType = EmploymentType.internal;

  String? _campusId;

  bool _isSubmitting = false;

  late Future<Map<String, String>> _campuses;

  bool get isEditing => widget.technician != null;

  Future<void> _submit(String? campusId) async {
    if (!_formKey.currentState!.validate()) return;

    if (_employmentType == EmploymentType.internal &&
        campusId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Internal Technicians require a campus'),
        ),
      );
      return;
    }

    final provider = context.read<TechnicianProvider>();

    setState(() => _isSubmitting = true);

    try {
      bool success;

      if (isEditing) {
        success = await provider.updateTechnician(
          technicianId: widget.technician!.technicianId,
          specialization: _specialization,
          employmentType: _employmentType,
          campusId: campusId,
          contactInfo: _contactInfo,
          companyName: _companyName,
        );
      } else {
        final userId =
        await _repository.findUserIdByEmail(_email);

        if (!mounted) return;

        if (userId == null) {
          throw Exception('No registered account found');
        }

        success = await provider.registerTechnician(
          userId: userId,
          specialization: _specialization,
          employmentType: _employmentType,
          campusId: campusId,
          contactInfo: _contactInfo,
          companyName: _companyName,
        );
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            provider.error ??
                (success ? 'Technician saved' : 'Operation failed'),
          ),
        ),
      );

      if (success) Navigator.pop(context);

    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  void initState() {
    super.initState();

    _campuses = _repository.fetchAvailableCampuses();

    final technician = widget.technician;

    if (technician != null) {
      _specialization = technician.specialization;
      _contactInfo = technician.contactInfo ?? '';
      _companyName = technician.companyName ?? '';
      _employmentType = technician.employmentType;

      _campusId = context
          .read<TechnicianProvider>()
          .technicianCampusId(technician);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TechnicianProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEditing ? 'Edit Technician' : 'Register Technician',
        ),
      ),

      body: FutureBuilder<Map<String, String>>(
        future: _campuses,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(snapshot.error.toString()),
            );
          }
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }
          final campuses = snapshot.data!;
          final selectedCampus = campuses.containsKey(_campusId) ? _campusId : null;
          return Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (isEditing)
                  Text(
                    provider.technicianName(widget.technician!),
                    style: const TextStyle(fontSize: 22),
                  )
                else
                  TextFormField(
                    decoration: const InputDecoration(
                      labelText: 'Existing account email',
                    ),
                    keyboardType: TextInputType.emailAddress,
                    onChanged: (value) => _email = value,
                    validator: (value) =>
                    value == null || value.trim().isEmpty
                        ? 'Email is required'
                        : null,
                  ),
                TextFormField(
                  initialValue: _specialization,
                  decoration: const InputDecoration(
                    labelText: 'Specialization',
                  ),
                  onChanged: (value) => _specialization = value,
                  validator: (value) =>
                  value == null || value.trim().isEmpty
                      ? 'Specialization is required'
                      : null,
                ),
                TextFormField(
                  initialValue: _contactInfo,
                  decoration: const InputDecoration(
                    labelText: 'Contact information',
                  ),
                  onChanged: (value) => _contactInfo = value,
                ),
                const SizedBox(height: 16),
                const Text('Employment type'),
                DropdownButtonFormField<EmploymentType>(
                  isExpanded: true,
                  initialValue: _employmentType,
                  decoration: const InputDecoration(labelText: 'Employment type',),
                  items: EmploymentType.values.map((type) {
                    return DropdownMenuItem(
                      value: type,
                      child: Text(type.name),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _employmentType = value);
                    }
                  },
                ),
                if (_employmentType == EmploymentType.external)
                  TextFormField(
                    initialValue: _companyName,
                    decoration: const InputDecoration(
                      labelText: 'Company name',
                    ),
                    onChanged: (value) => _companyName = value,
                    validator: (value) =>
                    value == null || value.trim().isEmpty
                        ? 'Company name is required'
                        : null,
                  ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: ValueKey(selectedCampus),
                  isExpanded: true,
                  initialValue: selectedCampus ?? '',
                  decoration: const InputDecoration(labelText: 'Campus affiliation',),
                  items: [
                    const DropdownMenuItem(
                      value: '',
                      child: Text('No campus'),
                    ),
                    for (final campus in campuses.entries)
                      DropdownMenuItem(
                        value: campus.key,
                        child: Text(campus.value),
                      ),
                  ],
                  onChanged: (value) {
                    setState(() {
                      _campusId =
                      value == '' ? null : value;
                    });
                  },
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _isSubmitting || provider.isSaving || provider.isLoading
                      ? null : () => _submit(selectedCampus),
                  child: ReportingUi.buttonContent(
                    loading: _isSubmitting,
                    label: isEditing
                        ? 'Save changes'
                        : 'Register Technician',
                    loadingLabel: 'Saving...',
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}