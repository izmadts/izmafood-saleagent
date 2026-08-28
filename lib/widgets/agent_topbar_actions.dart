import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/agent_model.dart';
import '../providers/notification_provider.dart';

/// Bell (with unread badge) + avatar (with a verified checkmark for an
/// approved/active agent) shown in the AppBar of every main screen. Tapping
/// the bell opens the notification history; tapping the avatar opens the
/// agent's own profile.
List<Widget> agentTopBarActions(BuildContext context, {required Agent? agent}) {
  final unreadCount = context.watch<NotificationProvider>().unreadCount;

  return [
    IconButton(
      tooltip: 'Notifications',
      onPressed: () => Navigator.pushNamed(context, '/notifications'),
      icon: Badge(
        label: Text(unreadCount > 99 ? '99+' : '$unreadCount'),
        isLabelVisible: unreadCount > 0,
        child: const Icon(Icons.notifications_outlined),
      ),
    ),
    Padding(
      padding: const EdgeInsets.only(right: 12, left: 4),
      child: GestureDetector(
        onTap: () => Navigator.pushNamed(context, '/profile'),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: Colors.white,
              child: CircleAvatar(
                radius: 16,
                backgroundColor: Colors.blue.shade700,
                child: Text(
                  _initials(agent?.name),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ),
            if (agent?.isActive ?? false)
              Positioned(
                bottom: -2,
                right: -2,
                child: Container(
                  padding: const EdgeInsets.all(1),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: const Icon(Icons.verified, size: 14, color: Colors.blue),
                ),
              ),
          ],
        ),
      ),
    ),
  ];
}

String _initials(String? name) {
  if (name == null || name.trim().isEmpty) return '?';
  final parts = name.trim().split(RegExp(r'\s+'));
  final first = parts.first.isNotEmpty ? parts.first[0] : '';
  final last = parts.length > 1 && parts.last.isNotEmpty ? parts.last[0] : '';
  return (first + last).toUpperCase();
}
