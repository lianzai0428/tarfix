import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';
import 'package:tarfix/features/reporting/screens/report_detail_screen.dart';

// Displays personal status update notifications with offline SQLite fallback.
class NotificationsScreen extends StatefulWidget {
  final String userId;

  const NotificationsScreen({
    super.key,
    required this.userId,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ReportingProvider>().loadNotifications(widget.userId);
    });
  }

  Widget _withMaterialLocalizations(Widget child) {
    return Localizations(
      locale: const Locale('en', 'US'),
      delegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
      ],
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportingProvider>();
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');

    return _withMaterialLocalizations(
      Scaffold(
        appBar: AppBar(
          title: const Text('Notifications'),
          actions: [
            IconButton(
              tooltip: 'Refresh Notifications',
              icon: const Icon(Icons.refresh),
              onPressed: provider.isLoading
                  ? null
                  : () => provider.loadNotifications(widget.userId),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () => provider.loadNotifications(widget.userId),
          child: provider.notifications.isEmpty
              ? ListView(
            children: const [
              SizedBox(height: 120),
              Center(
                child: Text(
                  'No notifications yet.\nUpdates on your maintenance reports will appear here.',
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          )
              : ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: provider.notifications.length,
            itemBuilder: (context, index) {
              final item = provider.notifications[index];
              final formattedDate =
              dateFormat.format(item.createdAt.toLocal());

              return Card(
                color: item.isRead ? null : Colors.deepPurple.shade50,
                margin: const EdgeInsets.symmetric(vertical: 6),
                child: ListTile(
                  leading: Icon(
                    item.isRead
                        ? Icons.notifications_none
                        : Icons.notifications_active,
                    color: item.isRead
                        ? Colors.grey.shade600
                        : Colors.deepPurple,
                  ),
                  title: Text(
                    item.title,
                    style: TextStyle(
                      fontWeight: item.isRead
                          ? FontWeight.normal
                          : FontWeight.bold,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(item.message),
                      const SizedBox(height: 4),
                      Text(
                        formattedDate,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                  trailing: item.isRead
                      ? null
                      : const Icon(
                    Icons.circle,
                    size: 10,
                    color: Colors.deepPurple,
                  ),
                  onTap: () async {
                    if (!item.isRead) {
                      await provider.markNotificationAsRead(
                        widget.userId,
                        item.notificationId,
                      );
                    }

                    if (!context.mounted || item.reportId == null) return;

                    final hasReport = provider.reports
                        .any((r) => r.reportId == item.reportId);
                    if (hasReport) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ReportDetailScreen(
                            reportId: item.reportId!,
                            userId: widget.userId,
                          ),
                        ),
                      );
                    }
                  },
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}