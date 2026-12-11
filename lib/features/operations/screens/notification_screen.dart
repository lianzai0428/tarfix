import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/providers/notification_provider.dart';

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key});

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

        if (provider.error != null)
          Text(provider.error!),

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
                if (provider.notifications.isEmpty)
                  const Center(child: Text('No notifications')),

                for (final item in provider.notifications)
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
                          fontWeight: item.isRead
                              ? FontWeight.normal
                              : FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(item.message),
                      onTap: provider.isSaving
                          ? null
                          : () {
                        if (!item.isRead) {
                          provider.markAsRead(
                            item.notificationId,
                          );
                        }
                      },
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