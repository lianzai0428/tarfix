import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/technician.dart';
import '../providers/technician_provider.dart';
import 'technician_form_screen.dart';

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
            Text(provider.error!),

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
                  if (provider.filteredTechnicians.isEmpty)
                    const Text('No matching Technicians'),

                  for (final technician
                  in provider.filteredTechnicians)
                    Card(
                      child: ListTile(
                        title: Text(
                          provider.technicianName(technician),
                        ),
                        subtitle: Text(
                          '${technician.specialization}\n'
                              '${provider.technicianCampusName(technician) ?? 'No campus'}\n'
                              '${technician.employmentType.name}',
                        ),
                        isThreeLine: true,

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