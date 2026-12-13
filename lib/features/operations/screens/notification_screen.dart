import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/notification_provider.dart';

import 'package:intl/intl.dart';

import '../../../core/models/app_notification.dart';

import '../providers/work_order_provider.dart';
import '../providers/report_lifecycle_provider.dart';
import '../../reporting/widgets/reporting_ui.dart';
import 'work_order_details_screen.dart';
import 'report_details_screen.dart';

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

  Future<void> _openNotification(
      BuildContext context,
      AppNotification item,
  ) async {
    final notifications = context.read<NotificationProvider>();
    final orders = context.read<WorkOrderProvider>();

    if (!item.isRead) {
      await notifications.markAsRead(item.notificationId);
    }
    if (!context.mounted) return;

    Widget? destination;

    if (item.workOrderId != null) {
      await orders.loadWorkOrders();
      if (!context.mounted) return;
      if (!orders.isLoading &&
          !orders.isSaving &&
          !orders.isUsingCache &&
          orders.error == null &&
          orders.findWorkOrder(item.workOrderId!) != null) {
        destination = WorkOrderDetailsScreen(
          workOrderId: item.workOrderId!,
        );
      }
    } else if (item.reportId != null && !orders.isTechnician) {
      final reports = context.read<ReportLifecycleProvider>();
      await reports.loadReports();
      if (!context.mounted) return;
      if (!reports.isLoading &&
          reports.error == null &&
          reports.findReport(item.reportId!) != null) {
        destination = ReportDetailsScreen(
          reportId: item.reportId!,
        );
      }
    }
    if (destination != null) {
      final screen = destination;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => screen,
        ),
      );
    } else if (item.workOrderId != null ||
        item.reportId != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'The related item is no longer accessible '
                'or could not be loaded.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    return Column(
      children: [
        ListTile(
          title: Text('${provider.unreadCount} unread'),
          trailing: TextButton(
            onPressed: provider.isSaving ||
                provider.isLoading ||
                !provider.hasUnread
                ? null
                : () => provider.markAllAsRead(),
            child: const Text('Mark all as read'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: TextFormField(
            initialValue: provider.searchQuery,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search notifications',
            ),
            onChanged: provider.setSearchQuery,
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: Text('All (${provider.totalCount})'),
              selected: provider.readFilter == null,
              onSelected: (_) => provider.setReadFilter(null),
            ),
            ChoiceChip(
              label: Text('Unread (${provider.unreadCount})'),
              selected: provider.readFilter == false,
              onSelected: (_) => provider.setReadFilter(false),
            ),
            ChoiceChip(
              label: Text('Read (${provider.readCount})'),
              selected: provider.readFilter == true,
              onSelected: (_) => provider.setReadFilter(true),
            ),
          ],
        ),
        if (provider.error != null)
          ReportingUi.errorBanner(
            context,
            provider.error!,
          ),
        if (provider.warning != null)
          Text(provider.warning!),
        Expanded(
          child: provider.isLoading
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
            onRefresh: provider.loadNotifications,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                if (provider.filteredNotifications.isEmpty &&
                    provider.error == null)
                  ReportingUi.emptyState(
                    icon: Icons.notifications_none,
                    title: 'No notifications',
                    subtitle: 'There are no notifications matching your filters.',
                  ),
                for (final item in provider.filteredNotifications)
                  Card(
                    child: ListTile(
                      leading: Icon(
                        item.isRead
                            ? Icons.notifications_none
                            : Icons.notifications_active,
                      ),
                      title: Text(
                        item.title,
                        style: TextStyle(
                          fontWeight: item.isRead ? FontWeight.normal : FontWeight.bold,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(item.message),
                          const SizedBox(height: 6),
                          Text(
                            DateFormat('dd MMM yyyy, hh:mm a')
                                .format(item.createdAt.toLocal()),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      onTap: provider.isSaving || provider.isLoading
                          ? null
                          : () => _openNotification(context, item),
                      trailing: item.workOrderId != null ||
                          item.reportId != null
                          ? const Icon(Icons.chevron_right)
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}