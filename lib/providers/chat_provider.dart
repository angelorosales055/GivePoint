import 'package:flutter/foundation.dart';
import '../core/constants/app_messages.dart';
import '../core/network/api_client.dart';
import '../models/chat_models.dart';
import '../services/chat_service.dart';

class ChatProvider extends ChangeNotifier {
  ChatProvider({required this._service});

  final ChatService _service;

  List<ChatConversation> _conversations = const [];
  int _totalUnread = 0;
  bool _isLoading = false;
  String? _errorMessage;

  List<ChatConversation> get conversations => _conversations;
  int get totalUnread => _totalUnread;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> loadConversations({bool silent = false}) async {
    if (!silent) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    }

    try {
      final result = await _service.fetchConversations();
      _conversations = result.conversations;
      _totalUnread = result.totalUnread;
      _errorMessage = null;
    } on ApiException catch (e) {
      if (!silent) _errorMessage = e.message;
    } catch (_) {
      if (!silent) _errorMessage = AppMessages.connectionError;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<ChatConversation?> startOrOpenConversation({
    required int centerId,
    String? initialMessage,
    List<String> offeredItems = const [],
    String? dropoffSchedule,
  }) async {
    try {
      final conv = await _service.startOrOpenConversation(
        centerId: centerId,
        initialMessage: initialMessage,
        offeredItems: offeredItems,
        dropoffSchedule: dropoffSchedule,
      );
      _upsertLocalConversation(conv);
      return conv;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return null;
    } catch (_) {
      _errorMessage = AppMessages.connectionError;
      notifyListeners();
      return null;
    }
  }

  Future<ConversationMessagesResult?> fetchMessages(int conversationId) async {
    try {
      final result = await _service.fetchMessages(conversationId);
      _upsertLocalConversation(result.conversation);
      return result;
    } catch (_) {
      return null;
    }
  }

  Future<ChatMessage?> sendMessage({
    required int conversationId,
    required String body,
    String messageType = 'text',
    List<String> offeredItems = const [],
    String? dropoffSchedule,
    Uint8List? attachmentBytes,
    String? attachmentFileName,
    ChatConversation? conversationFallback,
  }) async {
    try {
      final msg = await _service.sendMessage(
        conversationId: conversationId,
        body: body,
        messageType: messageType,
        offeredItems: offeredItems,
        dropoffSchedule: dropoffSchedule,
        attachmentBytes: attachmentBytes,
        attachmentFileName: attachmentFileName,
      );
      final preview = msg.hasAttachment && msg.body.startsWith('Sent a ')
          ? (msg.hasImageAttachment
              ? '📷 Photo attachment'
              : '📎 ${msg.attachmentName ?? 'Attachment'}')
          : msg.body;
      _touchConversation(
        conversationId,
        preview,
        msg.createdAt,
        fallback: conversationFallback,
      );
      // Immediately sync inbox with server so brand-new threads never miss an update.
      loadConversations(silent: true);
      return msg;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return null;
    } catch (_) {
      _errorMessage = AppMessages.connectionError;
      notifyListeners();
      return null;
    }
  }

  Future<ChatMessage?> updateOfferStatus({
    required int conversationId,
    required int messageId,
    required String status,
    String? declineReason,
  }) async {
    try {
      final updated = await _service.updateOfferStatus(
        conversationId: conversationId,
        messageId: messageId,
        status: status,
        declineReason: declineReason,
      );
      loadConversations(silent: true);
      return updated;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<({ChatMessage? message, String? error})> verifyHandover({
    required int conversationId,
    required int messageId,
    String? code,
  }) async {
    try {
      final updated = await _service.verifyHandover(
        conversationId: conversationId,
        messageId: messageId,
        code: code,
      );
      loadConversations(silent: true);
      return (message: updated, error: null);
    } on ApiException catch (e) {
      _errorMessage = e.message;
      notifyListeners();
      return (message: null, error: e.message);
    } catch (_) {
      return (message: null, error: AppMessages.connectionError);
    }
  }

  void _upsertLocalConversation(ChatConversation conv) {
    final next = _conversations.where((c) => c.id != conv.id).toList();
    next.insert(0, conv);
    next.sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
    _conversations = next;
    _totalUnread = _conversations.fold<int>(0, (acc, c) => acc + c.unreadCount);
    notifyListeners();
  }

  void _touchConversation(
    int convId,
    String lastText,
    DateTime at, {
    ChatConversation? fallback,
  }) {
    final exists = _conversations.any((c) => c.id == convId);
    if (!exists && fallback != null) {
      _upsertLocalConversation(
        fallback.copyWith(
          lastMessageText: lastText,
          lastMessageAt: at,
          unreadCount: 0,
        ),
      );
      return;
    }
    _conversations = _conversations.map((c) {
      if (c.id != convId) return c;
      return c.copyWith(
        lastMessageText: lastText,
        lastMessageAt: at,
        unreadCount: 0,
      );
    }).toList()
      ..sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
    _totalUnread = _conversations.fold<int>(0, (acc, c) => acc + c.unreadCount);
    notifyListeners();
  }

  void clear() {
    _conversations = const [];
    _totalUnread = 0;
    _isLoading = false;
    _errorMessage = null;
    notifyListeners();
  }
}
