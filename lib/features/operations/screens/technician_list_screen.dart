import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/technician.dart';
import '../providers/technician_provider.dart';
import 'technician_form_screen.dart';
import '../../../core/enums/employment_type.dart';
import '../../reporting/widgets/reporting_ui.dart';

class TechnicianListScreen extends StatelessWidget {
  const TechnicianListScreen({super.key});

  Future<void> _confirmStatus(
      BuildContext context,
      Technician technician,
      bool isActive,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          isActive
              ? 'Activate Technician?'
              : 'Deactivate Technician?',
        ),
        content: Text(
          isActive
              ? 'This Technician can receive new WorkOrders.'
              : 'This Technician will no longer receive new WorkOrders.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final provider = context.read<TechnicianProvider>();

    final success = await provider.setTechnicianActive(
      technicianId: technician.technicianId,
      isActive: isActive,
    );

    if (!context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          provider.error ??
              (success ? 'Status updated' : 'Update failed'),
        ),
      ),
    );
  }

  void _showFilters(BuildContext context) {
    final provider = context.read<TechnicianProvider>();
    showDialog<void>(
      context: context,
      builder: (_) =>
      ChangeNotifierProvider<TechnicianProvider>.value(
        value: provider,
        child: Consumer<TechnicianProvider>(
          builder: (context, provider, _) {
            final campuses = provider.campusOptions;
            final specializations = provider.specializations;
            return AlertDialog(
              title: const Text('Filter Technicians'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Employment Type'),
                    DropdownButton<EmploymentType>(
                      isExpanded: true,
                      value: provider.employmentFilter,
                      items: [
                        const DropdownMenuItem<EmploymentType>(
                          value: null,
                          child: Text('All employment types'),
                        ),
                        for (final type in EmploymentType.values)
                          DropdownMenuItem(
                            value: type,
                            child: Text(type.name),
                          ),
                      ],
                      onChanged: provider.setEmploymentFilter,
                    ),
                    const SizedBox(height: 12),
                    const Text('Status'),
                    DropdownButton<bool>(
                      isExpanded: true,
                      value: provider.activeFilter,
                      items: const [
                        DropdownMenuItem<bool>(
                          value: null,
                          child: Text('All statuses'),
                        ),
                        DropdownMenuItem(
                          value: true,
                          child: Text('Active'),
                        ),
                        DropdownMenuItem(
                          value: false,
                          child: Text('Inactive'),
                        ),
                      ],
                      onChanged: provider.setActiveFilter,
                    ),
                    const SizedBox(height: 12),
                    const Text('Specialization'),
                    DropdownButton<String>(
                      isExpanded: true,
                      value: specializations.contains(provider.specializationFilter,)
                          ? provider.specializationFilter
                          : null,
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: Text('All specializations'),
                        ),
                        for (final specialization
                        in specializations)
                          DropdownMenuItem(
                            value: specialization,
                            child: Text(
                              specialization,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged:
                      provider.setSpecializationFilter,
                    ),
                    const SizedBox(height: 12),
                    const Text('Campus'),
                    DropdownButton<String>(
                      isExpanded: true,
                      value: campuses.containsKey(provider.campusFilter,)
                          ? provider.campusFilter
                          : null,
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: Text('All campuses'),
                        ),
                        for (final campus in campuses.entries)
                          DropdownMenuItem(
                            value: campus.key,
                            child: Text(campus.value),
                          ),
                      ],
                      onChanged: provider.setCampusFilter,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    provider.setEmploymentFilter(null);
                    provider.setActiveFilter(null);
                    provider.setSpecializationFilter(null);
                    provider.setCampusFilter(null);
                  },
                  child: const Text('Clear Filters'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Done'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TechnicianProvider>();
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Text(
            '${provider.totalCount} Technicians | '
                '${provider.activeCount} active',
          ),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: provider.searchQuery,
            decoration: const InputDecoration(
              labelText: 'Search Technicians',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: provider.setSearchQuery,
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _showFilters(context),
            icon: const Icon(Icons.filter_list),
            label: const Text('Filter Technicians'),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: provider.isSaving || provider.isLoading
                ? null
                : () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                  const TechnicianFormScreen(),
                ),
              );
            },
            icon: const Icon(Icons.person_add),
            label: const Text('Register Technician'),
          ),
          if (provider.error != null)
            ReportingUi.errorBanner(context, provider.error!,),
          Expanded(
            child: provider.isLoading
                ? const Center(
              child: CircularProgressIndicator(),
            )
                : RefreshIndicator(
              onRefresh: provider.loadTechnicians,
              child: ListView(
                physics:
                const AlwaysScrollableScrollPhysics(),
                children: [
                  if (provider.filteredTechnicians.isEmpty &&
                      provider.error == null)
                    ReportingUi.emptyState(
                      icon: Icons.engineering_outlined,
                      title: 'No technicians found',
                      subtitle: 'No technicians match your current filters.',
                    ),
                  for (final technician
                  in provider.filteredTechnicians)
                    Card(
                      child: ListTile(
                        title: Text(
                          provider.technicianName(technician),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(technician.specialization),
                            Text(
                              provider.technicianCampusName(technician)
                                  ?? 'No campus',
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                ReportingUi.statusBadge(technician.isActive ? 'active' : 'inactive',),
                                ReportingUi.statusBadge(technician.employmentType.name,),
                              ],
                            ),
                          ],
                        ),
                        trailing: Switch(
                          value: technician.isActive,
                          onChanged: provider.isSaving
                              ? null
                              : (value) => _confirmStatus(
                            context,
                            technician,
                            value,
                          ),
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  TechnicianFormScreen(
                                    technician: technician,
                                  ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}