import 'package:flutter/material.dart';

Color statusColor(String status) {
  switch (status.toLowerCase()) {
    case 'paid':
    case 'active':
    case 'completed':
      return Colors.green;
    case 'confirmed':
      return Colors.blue;
    case 'partial':
      return Colors.orange;
    case 'draft':
    case 'pending':
      return Colors.grey;
    case 'cancelled':
      return Colors.red;
    default:
      return Colors.blueGrey;
  }
}

class StatusBadge extends StatelessWidget {
  final String status;
  final String? label;

  const StatusBadge({super.key, required this.status, this.label});

  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label ?? status,
        style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12),
      ),
    );
  }
}
