import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/report_lifecycle_provider.dart';
import '../providers/work_order_provider.dart';
import '../providers/technician_provider.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final reports = context.watch<ReportLifecycleProvider>();
    final orders = context.watch<WorkOrderProvider>();
    final technicians = context.watch<TechnicianProvider>();

    final oldest =
    reports.oldestReportNeedingWorkOrder(orders.orders);

    return RefreshIndicator(
      onRefresh: () async {
        await reports.loadReports();
        await orders.loadWorkOrders();
        await technicians.loadTechnicians();
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Maintenance Overview',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),

          if (reports.isLoading ||
              orders.isLoading ||
              technicians.isLoading)
            const LinearProgressIndicator(),

          if (reports.error != null)
            Text(reports.error!),

          if (orders.error != null)
            Text(orders.error!),

          if (technicians.error != null)
            Text(technicians.error!),

          const SizedBox(height: 16),

          const Text('Reports'),

          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Total reports'),
                  trailing: Text('${reports.totalCount}'),
                ),
                ListTile(
                  title: const Text('Pending'),
                  trailing: Text('${reports.pendingCount}'),
                ),
                ListTile(
                  title: const Text('In progress'),
                  trailing: Text('${reports.inProgressCount}'),
                ),
                ListTile(
                  title: const Text('Resolved'),
                  trailing: Text('${reports.resolvedCount}'),
                ),
                ListTile(
                  title: const Text('Reopened'),
                  trailing: Text('${reports.reopenedCount}'),
                ),
                ListTile(
                  title: const Text('Closed'),
                  trailing: Text('${reports.closedCount}'),
                ),
              ],
            ),
          ),

          const Text('Work Orders'),

          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Total work orders'),
                  trailing: Text('${orders.totalCount}'),
                ),
                ListTile(
                  title: const Text('Active'),
                  trailing: Text('${orders.activeCount}'),
                ),
                ListTile(
                  title: const Text('High priority'),
                  trailing: Text('${orders.highPriorityCount}'),
                ),
                ListTile(
                  title: const Text('Overdue'),
                  trailing: Text('${orders.overdueCount}'),
                ),
                ListTile(
                  title: const Text('Awaiting verification'),
                  trailing: Text(
                    '${orders.awaitingVerificationCount}',
                  ),
                ),
                ListTile(
                  title: const Text('Closed'),
                  trailing: Text('${orders.closedCount}'),
                ),
              ],
            ),
          ),

          const Text('Attention Required'),

          Card(
            child: ListTile(
              leading: const Icon(Icons.warning_amber),
              title: Text(
                oldest == null
                    ? 'No reports awaiting work order'
                    : oldest['title'],
              ),
              subtitle: oldest == null
                  ? null
                  : Text('${oldest['report_code']}'),
            ),
          ),

          const Text('Technicians'),

          Card(
            child: Column(
              children: [
                ListTile(
                  title: const Text('Total technicians'),
                  trailing: Text('${technicians.totalCount}'),
                ),
                ListTile(
                  title: const Text('Active'),
                  trailing: Text('${technicians.activeCount}'),
                ),
                ListTile(
                  title: const Text('Inactive'),
                  trailing: Text('${technicians.inactiveCount}'),
                ),
              ],
            ),
          ),

          const Text('Technician Workload'),

          for (final technician in technicians.activeTechnicians)
            Card(
              child: ListTile(
                leading: const Icon(Icons.engineering),
                title: Text(
                  technicians.technicianName(technician),
                ),
                subtitle: Text(technician.specialization),
                trailing: Text(
                  '${technicians.activeJobCount(
                    technician.technicianId,
                    orders.orders,
                  )} jobs',
                ),
              ),
            ),
        ],
      ),
    );
  }
}