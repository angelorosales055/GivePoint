class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    required this.message,
    this.centerId,
    this.conversationId,
    this.readAt,
    this.createdAt,
  });

  final int id;
  final int userId;
  final int? centerId;
  final int? conversationId;
  final String type;
  final String title;
  final String message;
  final DateTime? readAt;
  final DateTime? createdAt;

  bool get isRead => readAt != null;

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: (json['id'] as num).toInt(),
      userId: (json['user_id'] as num).toInt(),
      centerId: (json['center_id'] as num?)?.toInt(),
      conversationId: (json['conversation_id'] as num?)?.toInt(),
      type: json['type'] as String? ?? 'info',
      title: json['title'] as String? ?? '',
      message: json['message'] as String? ?? '',
      readAt: json['read_at'] != null
          ? DateTime.tryParse(json['read_at'] as String)
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  AppNotification copyWith({DateTime? readAt}) {
    return AppNotification(
      id: id,
      userId: userId,
      centerId: centerId,
      conversationId: conversationId,
      type: type,
      title: title,
      message: message,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt,
    );
  }
}
