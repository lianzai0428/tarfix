import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../reporting/widgets/reporting_ui.dart';
import '../providers/report_lifecycle_provider.dart';
import '../providers/work_order_provider.dart';
import '../providers/technician_provider.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  Widget _statCard(
      BuildContext context,
      String label,
      int count,
      IconData icon, {
        bool warning = false,
      }) {
    final theme = Theme.of(context);
    final color = warning ? theme.colorScheme.error : theme.colorScheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 12),
            Text(
              '$count',
              style: theme.textTheme.headlineMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(label),
          ],
        ),
      ),
    );
  }

  Widget _statGrid(List<Widget> cards) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final singleColumn = width < 300 || MediaQuery.textScalerOf(context).scale(14) > 18;
        final cardWidth = singleColumn ? width : (width - 8) / 2;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final card in cards)
              SizedBox(
                width: cardWidth,
                child: card,
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final reports = context.watch<ReportLifecycleProvider>();
    final orders = context.watch<WorkOrderProvider>();
    final technicians = context.watch<TechnicianProvider>();

    final oldest = reports.oldestReportNeedingWorkOrder(orders.orders);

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
            ReportingUi.errorBanner(context, reports.error!),
          if (orders.error != null)
            ReportingUi.errorBanner(context, orders.error!),
          if (technicians.error != null)
            ReportingUi.errorBanner(context, technicians.error!),
          const SizedBox(height: 16),
          const Text('Reports'),
          _statGrid([
            _statCard(
              context, 'Total reports',
              reports.totalCount, Icons.description,
            ),
            _statCard(
              context, 'Pending',
              reports.pendingCount, Icons.schedule,
            ),
            _statCard(
              context, 'In progress',
              reports.inProgressCount, Icons.build,
            ),
            _statCard(
              context, 'Resolved',
              reports.resolvedCount, Icons.check_circle_outline,
            ),
            _statCard(
              context, 'Reopened',
              reports.reopenedCount, Icons.refresh,
            ),
            _statCard(
              context, 'Closed',
              reports.closedCount, Icons.task_alt,
            ),
          ]),
          const Text('Work Orders'),
          _statGrid([
            _statCard(
              context, 'Total work orders',
              orders.totalCount, Icons.assignment,
            ),
            _statCard(
              context, 'Active',
              orders.activeCount, Icons.build,
            ),
            _statCard(
              context, 'High priority',
              orders.highPriorityCount, Icons.priority_high,
              warning: orders.highPriorityCount > 0,
            ),
            _statCard(
              context, 'Overdue',
              orders.overdueCount, Icons.warning_amber,
              warning: orders.overdueCount > 0,
            ),
            _statCard(
              context, 'Awaiting verification',
              orders.awaitingVerificationCount, Icons.fact_check,
            ),
            _statCard(
              context, 'Closed',
              orders.closedCount, Icons.task_alt,
            ),
          ]),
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