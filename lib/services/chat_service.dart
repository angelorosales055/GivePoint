import 'dart:typed_data';
import 'package:dio/dio.dart';
import '../core/network/api_client.dart';
import '../models/chat_models.dart';

class ConversationsPageResult {
  const ConversationsPageResult({
    required this.conversations,
    required this.totalUnread,
  });

  final List<ChatConversation> conversations;
  final int totalUnread;
}

class ConversationMessagesResult {
  const ConversationMessagesResult({
    required this.conversation,
    required this.messages,
  });

  final ChatConversation conversation;
  final List<ChatMessage> messages;
}

class ChatService {
  ChatService({required this._apiClient});

  final ApiClient _apiClient;

  Future<ConversationsPageResult> fetchConversations() async {
    final response =
        await _apiClient.get<Map<String, dynamic>>('/conversations');
    final raw = response.data?['data'] as List<dynamic>? ?? const [];
    final meta = response.data?['meta'] as Map<String, dynamic>? ?? const {};
    final list = raw
        .whereType<Map<String, dynamic>>()
        .map(ChatConversation.fromJson)
        .toList();
    final totalUnread = (meta['total_unread'] as num?)?.toInt() ??
        list.fold<int>(0, (acc, c) => acc + c.unreadCount);
    return ConversationsPageResult(
      conversations: list,
      totalUnread: totalUnread,
    );
  }

  Future<ChatConversation> startOrOpenConversation({
    required int centerId,
    String? initialMessage,
    List<String> offeredItems = const [],
    String? dropoffSchedule,
  }) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/conversations',
      data: {
        'center_id': centerId,
        if (initialMessage != null && initialMessage.trim().isNotEmpty)
          'initial_message': initialMessage.trim(),
        if (offeredItems.isNotEmpty) 'offered_items': offeredItems,
        if (dropoffSchedule != null && dropoffSchedule.trim().isNotEmpty)
          'dropoff_schedule': dropoffSchedule.trim(),
      },
    );
    return ChatConversation.fromJson(
      response.data!['data'] as Map<String, dynamic>,
    );
  }

  Future<ConversationMessagesResult> fetchMessages(int conversationId) async {
    final response = await _apiClient.get<Map<String, dynamic>>(
      '/conversations/$conversationId/messages',
    );
    final conv = ChatConversation.fromJson(
      response.data!['conversation'] as Map<String, dynamic>,
    );
    final raw = response.data?['data'] as List<dynamic>? ?? const [];
    final messages = raw
        .whereType<Map<String, dynamic>>()
        .map(ChatMessage.fromJson)
        .toList();
    return ConversationMessagesResult(
      conversation: conv,
      messages: messages,
    );
  }

  Future<ChatMessage> sendMessage({
    required int conversationId,
    required String body,
    String messageType = 'text',
    List<String> offeredItems = const [],
    String? dropoffSchedule,
    Uint8List? attachmentBytes,
    String? attachmentFileName,
  }) async {
    if (attachmentBytes != null && attachmentFileName != null) {
      final formData = FormData.fromMap({
        'message_type': messageType,
        'body': body.trim(),
        'attachment': MultipartFile.fromBytes(
          attachmentBytes,
          filename: attachmentFileName,
        ),
      });
      final response = await _apiClient.post<Map<String, dynamic>>(
        '/conversations/$conversationId/messages',
        data: formData,
      );
      return ChatMessage.fromJson(
        response.data!['data'] as Map<String, dynamic>,
      );
    }

    final response = await _apiClient.post<Map<String, dynamic>>(
      '/conversations/$conversationId/messages',
      data: {
        'message_type': messageType,
        'body': body.trim(),
        if (offeredItems.isNotEmpty) 'offered_items': offeredItems,
        if (dropoffSchedule != null && dropoffSchedule.trim().isNotEmpty)
          'dropoff_schedule': dropoffSchedule.trim(),
      },
    );
    return ChatMessage.fromJson(
      response.data!['data'] as Map<String, dynamic>,
    );
  }

  Future<ChatMessage> updateOfferStatus({
    required int conversationId,
    required int messageId,
    required String status,
    String? declineReason,
  }) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/conversations/$conversationId/messages/$messageId/status',
      data: {
        'status': status,
        if (declineReason != null && declineReason.trim().isNotEmpty)
          'decline_reason': declineReason.trim(),
      },
    );
    return ChatMessage.fromJson(
      response.data!['data'] as Map<String, dynamic>,
    );
  }

  Future<ChatMessage> verifyHandover({
    required int conversationId,
    required int messageId,
    String? code,
  }) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/conversations/$conversationId/messages/$messageId/verify-handover',
      data: {
        if (code != null && code.trim().isNotEmpty) 'code': code.trim(),
      },
    );
    return ChatMessage.fromJson(
      response.data!['data'] as Map<String, dynamic>,
    );
  }
}
