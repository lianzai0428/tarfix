import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/enums/work_order_status.dart';
import '../providers/work_order_provider.dart';
import 'work_order_details_screen.dart';

class WorkOrderListScreen extends StatelessWidget {
  const WorkOrderListScreen({super.key});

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