import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_provider.dart';
import '../../widgets/error_retry_view.dart';
import '../../widgets/shimmer_skeleton.dart';
import '../../widgets/user_avatar.dart';
import 'chat_screen.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _tryLoad();
    });
  }

  void _tryLoad() {
    try {
      context.read<ChatProvider>().loadConversations();
    } on ProviderNotFoundException {
      // Safe no-op in standalone widget tests.
    }
  }

  String _formatWhen(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    if (local.year == now.year &&
        local.month == now.month &&
        local.day == now.day) {
      return DateFormat('h:mm a').format(local);
    }
    return DateFormat('d MMM').format(local);
  }

  @override
  Widget build(BuildContext context) {
    ChatProvider? chatProvider;
    try {
      chatProvider = context.watch<ChatProvider>();
    } on ProviderNotFoundException {
      chatProvider = null;
    }
    UserModel? user;
    try {
      user = context.watch<AuthProvider>().user;
    } on ProviderNotFoundException {
      user = null;
    }

    final isOrg = user?.role == UserRole.organization;
    final bg = AppColors.backgroundOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            await chatProvider?.loadConversations();
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Text(
                'Messages',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: heading,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isOrg
                    ? 'Chat with donors and confirm drop-off offers.'
                    : 'Coordinate drop-offs with Davao donation centers.',
                style: TextStyle(fontSize: 13.5, color: muted),
              ),
              const SizedBox(height: 18),
              if (chatProvider != null &&
                  chatProvider.isLoading &&
                  chatProvider.conversations.isEmpty)
                const CardListSkeleton(itemCount: 4)
              else if (chatProvider != null &&
                  chatProvider.errorMessage != null &&
                  chatProvider.conversations.isEmpty)
                ErrorRetryView(
                  title: 'Unable to load messages',
                  message: chatProvider.errorMessage!,
                  onRetry: () => chatProvider!.loadConversations(),
                )
              else if (chatProvider == null ||
                  chatProvider.conversations.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: AppColors.softSurfaceGradientOf(context),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 40,
                        color: AppColors.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No conversations yet',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: heading,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        isOrg
                            ? 'When a donor messages one of your centers or sends a donation offer, it will appear right here.'
                            : 'Open any Davao donation center, pick the items you want to bring, and tap Message center.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13.5, color: muted),
                      ),
                    ],
                  ),
                )
              else
                ...chatProvider.conversations.map((conv) {
                  final hasUnread = conv.unreadCount > 0;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        leading: UserAvatar(
                          name: conv.counterpartName,
                          avatarUrl: conv.counterpartAvatarUrl,
                          radius: 22,
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                conv.centerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: hasUnread
                                      ? FontWeight.w800
                                      : FontWeight.w700,
                                  color: heading,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _formatWhen(conv.lastMessageAt),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: hasUnread
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: hasUnread ? AppColors.primary : muted,
                              ),
                            ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 2),
                            Text(
                              conv.counterpartEmail.isNotEmpty
                                  ? '${conv.counterpartName} · ${conv.counterpartEmail}'
                                  : conv.counterpartName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    conv.lastMessageText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: hasUnread
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                      color: hasUnread ? heading : muted,
                                    ),
                                  ),
                                ),
                                if (hasUnread) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primary,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      '${conv.unreadCount}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                        onTap: () async {
                          await Navigator.of(context).push<void>(
                            MaterialPageRoute<void>(
                              builder: (_) => ChatScreen(conversation: conv),
                            ),
                          );
                          if (mounted) {
                            chatProvider?.loadConversations(silent: true);
                          }
                        },
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
    );
  }
}
