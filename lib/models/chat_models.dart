class ChatConversation {
  const ChatConversation({
    required this.id,
    required this.centerId,
    required this.centerName,
    required this.organizationName,
    required this.centerArea,
    required this.donorId,
    required this.organizationId,
    required this.counterpartName,
    required this.counterpartEmail,
    this.counterpartAvatarUrl,
    required this.lastMessageText,
    required this.lastMessageAt,
    required this.unreadCount,
  });

  final int id;
  final int centerId;
  final String centerName;
  final String organizationName;
  final String centerArea;
  final int donorId;
  final int organizationId;
  final String counterpartName;
  final String counterpartEmail;
  final String? counterpartAvatarUrl;
  final String lastMessageText;
  final DateTime lastMessageAt;
  final int unreadCount;

  factory ChatConversation.fromJson(Map<String, dynamic> json) {
    final avatar = (json['counterpart_avatar_url'] as String?)?.trim();
    return ChatConversation(
      id: (json['id'] as num).toInt(),
      centerId: (json['center_id'] as num).toInt(),
      centerName: json['center_name'] as String? ?? 'Donation Center',
      organizationName: json['organization_name'] as String? ?? '',
      centerArea: json['center_area'] as String? ?? '',
      donorId: (json['donor_id'] as num).toInt(),
      organizationId: (json['organization_id'] as num).toInt(),
      counterpartName: json['counterpart_name'] as String? ?? '',
      counterpartEmail: json['counterpart_email'] as String? ?? '',
      counterpartAvatarUrl:
          (avatar != null && avatar.isNotEmpty) ? avatar : null,
      lastMessageText: json['last_message_text'] as String? ?? '',
      lastMessageAt:
          DateTime.tryParse(json['last_message_at'] as String? ?? '') ??
              DateTime.now(),
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
    );
  }

  ChatConversation copyWith({
    String? lastMessageText,
    DateTime? lastMessageAt,
    int? unreadCount,
  }) {
    return ChatConversation(
      id: id,
      centerId: centerId,
      centerName: centerName,
      organizationName: organizationName,
      centerArea: centerArea,
      donorId: donorId,
      organizationId: organizationId,
      counterpartName: counterpartName,
      counterpartEmail: counterpartEmail,
      counterpartAvatarUrl: counterpartAvatarUrl,
      lastMessageText: lastMessageText ?? this.lastMessageText,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.messageType,
    required this.body,
    required this.offeredItems,
    this.dropoffSchedule,
    this.offerStatus,
    this.declineReason,
    this.attachmentUrl,
    this.attachmentName,
    this.attachmentType,
    this.handoverCode,
    this.handoverVerifiedAt,
    required this.createdAt,
  });

  final int id;
  final int conversationId;
  final int senderId;
  final String messageType; // 'text' | 'donation_offer'
  final String body;
  final List<String> offeredItems;
  final String? dropoffSchedule;
  final String? offerStatus; // 'pending' | 'confirmed' | 'received' | 'declined'
  final String? declineReason;
  final String? attachmentUrl;
  final String? attachmentName;
  final String? attachmentType; // 'image' | 'file'
  final String? handoverCode;
  final DateTime? handoverVerifiedAt;
  final DateTime createdAt;

  bool get isDonationOffer => messageType == 'donation_offer';
  bool get hasAttachment => attachmentUrl != null && attachmentUrl!.isNotEmpty;
  bool get hasImageAttachment => hasAttachment && attachmentType == 'image';

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final rawItems = json['offered_items'] as List<dynamic>? ?? const [];
    final rawReason = (json['decline_reason'] as String?)?.trim();
    final rawAttUrl = (json['attachment_url'] as String?)?.trim();
    final rawAttName = (json['attachment_name'] as String?)?.trim();
    final rawAttType = (json['attachment_type'] as String?)?.trim();
    final rawCode = (json['handover_code'] as String?)?.trim();
    return ChatMessage(
      id: (json['id'] as num).toInt(),
      conversationId: (json['conversation_id'] as num).toInt(),
      senderId: (json['sender_id'] as num).toInt(),
      messageType: json['message_type'] as String? ?? 'text',
      body: json['body'] as String? ?? '',
      offeredItems: rawItems.map((e) => e.toString()).toList(),
      dropoffSchedule:
          (json['dropoff_schedule'] as String?)?.trim().isNotEmpty == true
              ? (json['dropoff_schedule'] as String).trim()
              : null,
      offerStatus: json['offer_status'] as String?,
      declineReason:
          (rawReason != null && rawReason.isNotEmpty) ? rawReason : null,
      attachmentUrl:
          (rawAttUrl != null && rawAttUrl.isNotEmpty) ? rawAttUrl : null,
      attachmentName:
          (rawAttName != null && rawAttName.isNotEmpty) ? rawAttName : null,
      attachmentType:
          (rawAttType != null && rawAttType.isNotEmpty) ? rawAttType : null,
      handoverCode:
          (rawCode != null && rawCode.isNotEmpty) ? rawCode : null,
      handoverVerifiedAt: json['handover_verified_at'] != null
          ? DateTime.tryParse(json['handover_verified_at'] as String)
          : null,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
