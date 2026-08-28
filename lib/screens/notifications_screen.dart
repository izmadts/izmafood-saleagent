import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/app_notification_model.dart';
import '../providers/locale_provider.dart';
import '../providers/notification_provider.dart';
import '../utils/formatters.dart';
import '../widgets/state_views.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<NotificationProvider>().load());
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
        context.read<NotificationProvider>().loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  IconData _iconFor(String? type) {
    switch (type) {
      case 'sale_confirmed':
      case 'payment_approved':
        return Icons.check_circle;
      case 'sale_rejected':
      case 'payment_rejected':
        return Icons.cancel;
      default:
        return Icons.notifications;
    }
  }

  Color _colorFor(String? type) {
    switch (type) {
      case 'sale_confirmed':
      case 'payment_approved':
        return Colors.green;
      case 'sale_rejected':
      case 'payment_rejected':
        return Colors.red;
      default:
        return Colors.blue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationProvider>();
    final loc = context.watch<LocaleProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.t('notif_title')),
        actions: [
          if (provider.notifications.isNotEmpty)
            TextButton(
              onPressed: provider.unreadCount == 0 ? null : () => provider.markAllRead(),
              child: Text(
                loc.t('notif_mark_all_read'),
                style: const TextStyle(color: Colors.white),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => provider.load(),
        child: provider.isLoading && provider.notifications.isEmpty
            ? const Center(child: CircularProgressIndicator())
            : provider.error != null && provider.notifications.isEmpty
                ? ErrorStateView(message: provider.error!, onRetry: () => provider.load())
                : provider.notifications.isEmpty
                    ? EmptyStateView(icon: Icons.notifications_none, message: loc.t('notif_empty'))
                    : ListView.separated(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(12),
                        itemCount: provider.notifications.length + (provider.hasMore ? 1 : 0),
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          if (index >= provider.notifications.length) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 16),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }
                          final n = provider.notifications[index];
                          return _NotificationTile(
                            notification: n,
                            icon: _iconFor(n.type),
                            color: _colorFor(n.type),
                            onTap: () {
                              provider.markRead(n);
                              if (n.saleId != null) {
                                Navigator.pushNamed(context, '/sale-detail', arguments: n.saleId);
                              }
                            },
                          );
                        },
                      ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotification notification;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _NotificationTile({
    required this.notification,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: notification.isRead ? 0 : 2,
      color: notification.isRead ? null : color.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: notification.isRead ? Colors.grey.shade200 : color.withValues(alpha: 0.3)),
      ),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(icon, color: color),
        ),
        title: Text(
          notification.title,
          style: TextStyle(fontWeight: notification.isRead ? FontWeight.normal : FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(notification.body),
            const SizedBox(height: 4),
            Text(
              formatDateTime(notification.createdAt),
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
          ],
        ),
        trailing: notification.isRead
            ? null
            : Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
        isThreeLine: true,
      ),
    );
  }
}
