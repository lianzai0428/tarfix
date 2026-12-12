import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/enums/work_order_status.dart';
import '../providers/work_order_provider.dart';
import 'work_order_details_screen.dart';

import '../../../core/enums/priority.dart';
import '../providers/technician_provider.dart';

class WorkOrderListScreen extends StatelessWidget {
  const WorkOrderListScreen({super.key});

  void _showFilters(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) {
        final provider = context.watch<WorkOrderProvider>();
        final campuses = provider.campusOptions;
        if (provider.campusFilter != null) {
          campuses.putIfAbsent(
            provider.campusFilter!, () => 'Previously selected campus',
          );
        }

        final technicians = <String, String>{};

        if (!provider.isTechnician) {
          final technicianProvider =
          context.watch<TechnicianProvider>();

          for (final technician
          in technicianProvider.technicians) {
            technicians[technician.technicianId] = technicianProvider.technicianName(technician);
          }

          if (provider.technicianFilter != null) {
            technicians.putIfAbsent(
              provider.technicianFilter!, () => 'Previously selected technician',
            );
          }
        }

        return AlertDialog(
          title: const Text('WorkOrder Filters'),

          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Priority'),
                DropdownButton<String>(
                  isExpanded: true,
                  value: provider.priorityFilter?.name ?? 'all',
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('All priorities'),
                    ),
                    for (final priority in Priority.values)
                      DropdownMenuItem(
                        value: priority.name,
                        child: Text(priority.name),
                      ),
                  ],
                  onChanged: (value) {
                    provider.setPriorityFilter(
                      value == null || value == 'all'
                          ? null
                          : Priority.values.byName(value),
                    );
                  },
                ),
                const SizedBox(height: 12),
                const Text('Campus'),
                DropdownButton<String>(
                  isExpanded: true,
                  value: provider.campusFilter ?? 'all',
                  items: [
                    const DropdownMenuItem(
                      value: 'all',
                      child: Text('All campuses'),
                    ),
                    for (final campus in campuses.entries)
                      DropdownMenuItem(
                        value: campus.key,
                        child: Text(campus.value),
                      ),
                  ],
                  onChanged: (value) {
                    provider.setCampusFilter(
                      value == 'all' ? null : value,
                    );
                  },
                ),
                if (!provider.isTechnician) ...[
                  const SizedBox(height: 12),
                  const Text('Technician'),
                  DropdownButton<String>(
                    isExpanded: true,
                    value: provider.technicianFilter ?? 'all',
                    items: [
                      const DropdownMenuItem(
                        value: 'all',
                        child: Text('All technicians'),
                      ),
                      for (final technician
                      in technicians.entries)
                        DropdownMenuItem(
                          value: technician.key,
                          child: Text(technician.value),
                        ),
                    ],
                    onChanged: (value) {
                      provider.setTechnicianFilter(
                        value == 'all' ? null : value,
                      );
                    },
                  ),
                ],
                const SizedBox(height: 12),
                const Text('WorkOrder Source'),
                DropdownButton<String>(
                  isExpanded: true,
                  value: provider.reportBasedFilter == null
                      ? 'all'
                      : provider.reportBasedFilter!
                        ? 'report'
                        : 'event',
                  items: const [
                    DropdownMenuItem(
                      value: 'all',
                      child: Text('All sources'),
                    ),
                    DropdownMenuItem(
                      value: 'report',
                      child: Text('Maintenance reports'),
                    ),
                    DropdownMenuItem(
                      value: 'event',
                      child: Text('Maintenance events'),
                    ),
                  ],
                  onChanged: (value) {
                    provider.setReportBasedFilter(
                      value == null || value == 'all'
                          ? null
                          : value == 'report',
                    );
                  },
                ),
                const SizedBox(height: 12),
                const Text('Sort by'),
                DropdownButton<String>(
                  isExpanded: true,
                  value: provider.sortBy,
                  items: const [
                    DropdownMenuItem(
                      value: 'newest',
                      child: Text('Newest first'),
                    ),
                    DropdownMenuItem(
                      value: 'oldest',
                      child: Text('Oldest first'),
                    ),
                    DropdownMenuItem(
                      value: 'priority',
                      child: Text('Highest priority first'),
                    ),
                    DropdownMenuItem(
                      value: 'deadline',
                      child: Text('Earliest deadline first'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      provider.setSortBy(value);
                    }
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Overdue only'),
                  value: provider.overdueOnly,
                  onChanged: provider.setOverdueOnly,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<WorkOrderProvider>();
    final orders = provider.filteredOrders;

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          if (provider.isUsingCache)
            const Text('Offline — displaying cached WorkOrders'),
          Text('${orders.length} WorkOrders'),
          const SizedBox(height: 12),
          TextFormField(
            initialValue: provider.searchQuery,
            decoration: const InputDecoration(
              labelText: 'Search WorkOrders',
              prefixIcon: Icon(Icons.search),
              border: OutlineInputBorder(),
            ),
            onChanged: provider.setSearchQuery,
          ),
          DropdownButton<String>(
            isExpanded: true,
            value: provider.statusFilter?.value ?? 'all',
            items: [
              const DropdownMenuItem(
                value: 'all',
                child: Text('All statuses'),
              ),
              for (final status in WorkOrderStatus.values)
                DropdownMenuItem(
                  value: status.value,
                  child: Text(status.value),
                ),
            ],
            onChanged: (value) {
              provider.setStatusFilter(
                value == null || value == 'all'
                    ? null
                    : WorkOrderStatus.fromString(value),
              );
            },
          ),
          OutlinedButton.icon(
            icon: const Icon(Icons.filter_list),
            label: const Text('More Filters'),
            onPressed: () => _showFilters(context),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: provider.isLoading
                ? const Center(
              child: CircularProgressIndicator(),
            )
                : RefreshIndicator(
              onRefresh: provider.loadWorkOrders,
              child: ListView(
                physics:
                const AlwaysScrollableScrollPhysics(),
                children: [
                  if (provider.error != null)
                    ListTile(
                      title: Text(provider.error!),
                      trailing: IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: provider.loadWorkOrders,
                      ),
                    ),
                  if (orders.isEmpty &&
                      provider.error == null)
                    const Center(
                      child: Text('No WorkOrders found'),
                    ),
                  for (final order in orders)
                    Card(
                      child: ListTile(
                        title: Text(
                          provider.sourceTitle(order),
                        ),
                        subtitle: Text(
                          '${order.workOrderCode}\n'
                              '${order.status.value} | '
                              '${order.priority.name}',
                        ),
                        trailing: Icon(
                          order.isOverdue
                              ? Icons.warning_amber
                              : Icons.chevron_right,
                          color: order.isOverdue
                              ? Colors.red
                              : null,
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  WorkOrderDetailsScreen(
                                    workOrderId: order.workOrderId,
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