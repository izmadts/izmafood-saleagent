import '../utils/parsing.dart';

/// An admin action (sale/payment confirm/reject, and future policy/
/// commission announcements) recorded server-side - see WSERP's
/// AgentNotification/FcmService. Backs the in-app bell/history list, which
/// exists independently of whether the push itself ever reached this device.
class AppNotification {
  final int id;
  final String title;
  final String body;
  final String? type;
  final int? saleId;
  final bool isRead;
  final String? createdAt;

  AppNotification({
    required this.id,
    required this.title,
    required this.body,
    this.type,
    this.saleId,
    this.isRead = false,
    this.createdAt,
  });

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: asInt(json['id']),
      title: asString(json['title']),
      body: asString(json['body']),
      type: json['type']?.toString(),
      saleId: json['sale_id'] != null ? asInt(json['sale_id']) : null,
      isRead: asBool(json['is_read'], false),
      createdAt: json['created_at']?.toString(),
    );
  }
}
