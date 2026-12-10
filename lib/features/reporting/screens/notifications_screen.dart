import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tarfix/features/reporting/providers/reporting_provider.dart';
import 'package:tarfix/features/reporting/screens/report_detail_screen.dart';
import 'package:tarfix/features/reporting/widgets/reporting_ui.dart';

// Polished personal notification inbox with offline SQLite fallback.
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

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportingProvider>();
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm');

    return ReportingUi.withLocalizations(
      Scaffold(
        backgroundColor: ReportingColors.background,
        appBar: AppBar(
          backgroundColor: ReportingColors.surface,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          title: const Text(
            'Notifications',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: ReportingColors.textPrimary,
            ),
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh Notifications',
              icon: const Icon(
                Icons.refresh_rounded,
                color: ReportingColors.textPrimary,
              ),
              onPressed: provider.isLoading
                  ? null
                  : () => provider.loadNotifications(widget.userId),
            ),
            const SizedBox(width: 4),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: ReportingColors.border),
          ),
        ),
        body: RefreshIndicator(
          color: ReportingColors.primary,
          onRefresh: () => provider.loadNotifications(widget.userId),
          child: provider.notifications.isEmpty
              ? ListView(
            children: [
              const SizedBox(height: 70),
              ReportingUi.emptyState(
                icon: Icons.notifications_none_rounded,
                title: 'All caught up',
                subtitle:
                'Personal updates when admins or technicians update your maintenance reports will appear here.',
              ),
            ],
          )
              : ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: provider.notifications.length,
            itemBuilder: (context, index) {
              final item = provider.notifications[index];
              final formattedDate =
              dateFormat.format(item.createdAt.toLocal());
              final hasLinkedReport = item.reportId != null &&
                  provider.reports
                      .any((r) => r.reportId == item.reportId);

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: ReportingUi.cardDecoration(
                  color: item.isRead
                      ? ReportingColors.surface
                      : ReportingColors.primarySoft,
                  borderColor: item.isRead
                      ? ReportingColors.border
                      : ReportingColors.primary.withValues(alpha: 0.28),
                  radius: 16,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () async {
                        if (!item.isRead) {
                          await provider.markNotificationAsRead(
                            widget.userId,
                            item.notificationId,
                          );
                        }

                        if (!context.mounted || !hasLinkedReport) return;

                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ReportDetailScreen(
                              reportId: item.reportId!,
                              userId: widget.userId,
                            ),
                          ),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: item.isRead
                                    ? ReportingColors.background
                                    : ReportingColors.primary
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                item.isRead
                                    ? Icons.notifications_none_rounded
                                    : Icons.notifications_active_rounded,
                                size: 20,
                                color: item.isRead
                                    ? ReportingColors.textSecondary
                                    : ReportingColors.primary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment:
                                CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.title,
                                          style: TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: item.isRead
                                                ? FontWeight.w600
                                                : FontWeight.w700,
                                            color: ReportingColors
                                                .textPrimary,
                                          ),
                                        ),
                                      ),
                                      if (!item.isRead)
                                        Container(
                                          width: 8,
                                          height: 8,
                                          margin: const EdgeInsets.only(
                                            left: 8,
                                          ),
                                          decoration: const BoxDecoration(
                                            color:
                                            ReportingColors.primary,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    item.message,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      height: 1.4,
                                      color:
                                      ReportingColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Text(
                                        formattedDate,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          color: ReportingColors
                                              .textSecondary,
                                        ),
                                      ),
                                      if (hasLinkedReport) ...[
                                        const Spacer(),
                                        const Text(
                                          'View Report >',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color:
                                            ReportingColors.primary,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}