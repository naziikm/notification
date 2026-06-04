import 'dart:convert';

class NotificationPayload {
  const NotificationPayload({
    required this.title,
    required this.message,
    this.issueId,
    this.receivedAt,
  });

  final String title;
  final String message;
  final String? issueId;
  final DateTime? receivedAt;

  factory NotificationPayload.fromJson(Map<String, dynamic> json) {
    return NotificationPayload(
      title: json['title']?.toString() ?? 'Notification',
      message: json['message']?.toString() ?? '',
      issueId: json['issue_id']?.toString(),
      receivedAt: json['received_at'] != null
          ? DateTime.tryParse(json['received_at'].toString())
          : null,
    );
  }

  factory NotificationPayload.fromRawPayload(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return NotificationPayload.fromJson(decoded);
      }
    } catch (_) {}
    return NotificationPayload(title: 'Notification', message: raw);
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'message': message,
        if (issueId != null) 'issue_id': issueId,
        if (receivedAt != null) 'received_at': receivedAt!.toIso8601String(),
      };

  String toDisplayString() {
    final buffer = StringBuffer()
      ..writeln('Title: $title')
      ..writeln('Message: $message');
    if (issueId != null) buffer.writeln('Issue: $issueId');
    if (receivedAt != null) {
      buffer.writeln('Received: ${receivedAt!.toLocal()}');
    }
    return buffer.toString().trim();
  }

  NotificationPayload copyWith({DateTime? receivedAt}) {
    return NotificationPayload(
      title: title,
      message: message,
      issueId: issueId,
      receivedAt: receivedAt ?? this.receivedAt,
    );
  }
}
