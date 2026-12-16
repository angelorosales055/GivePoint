import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_notification.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/org_centers_provider.dart';
import '../../widgets/error_retry_view.dart';
import 'registration_status_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.tileLayerOverride});

  final Widget? tileLayerOverride;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<NotificationsProvider>().loadNotifications();
    });
  }

  IconData _iconForType(String type) {
    switch (type) {
      case 'registration_approved':
        return Icons.check_circle_outline_rounded;
      case 'registration_rejected':
        return Icons.assignment_late_outlined;
      case 'chat_message':
        return Icons.chat_bubble_outline_rounded;
      case 'donation_offer':
      case 'donation_offer_status':
        return Icons.volunteer_activism_outlined;
      case 'subscription_activated':
        return Icons.workspace_premium_rounded;
      case 'tip_received':
        return Icons.favorite_rounded;
      case 'center_review':
        return Icons.star_rounded;
      case 'center_complaint':
        return Icons.flag_outlined;
      default:
        return Icons.schedule_rounded;
    }
  }

  Color _colorForType(String type) {
    switch (type) {
      case 'registration_approved':
      case 'chat_message':
      case 'donation_offer':
      case 'donation_offer_status':
      case 'subscription_activated':
      case 'tip_received':
      case 'center_review':
        return AppColors.primary;
      case 'registration_rejected':
      case 'center_complaint':
        return AppColors.danger;
      default:
        return AppColors.warning;
    }
  }

  Future<void> _openCenterFromNotification(AppNotification item) async {
    await context.read<NotificationsProvider>().markAsRead(item.id);
    if (!mounted || item.centerId == null) return;

    final orgProvider = context.read<OrgCentersProvider>();
    if (orgProvider.centers.isEmpty) {
      await orgProvider.loadCenters();
    }
    if (!mounted) return;
    final match = orgProvider.centers
        .where((c) => c.id == item.centerId)
        .firstOrNull;
    if (match == null) return;

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RegistrationStatusScreen(
          centerId: match.id,
          initialCenter: match,
          tileLayerOverride: widget.tileLayerOverride,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<NotificationsProvider>();
    final items = provider.notifications;
    final bg = AppColors.backgroundOf(context);
    final card = AppColors.cardOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final mint = AppColors.mintSurfaceOf(context);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => provider.loadNotifications(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Text(
                'Notifications',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: heading,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Registration updates, all in one place.',
                style: TextStyle(fontSize: 14, color: muted),
              ),
              const SizedBox(height: 18),
              Text(
                'LATEST UPDATES',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: muted,
                ),
              ),
              const SizedBox(height: 10),
              if (provider.isLoading && items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (provider.errorMessage != null && items.isEmpty)
                ErrorRetryView(
                  title: 'Unable to load notifications',
                  message: provider.errorMessage!,
                  onRetry: () => provider.loadNotifications(),
                )
              else if (items.isEmpty)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: mint,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.notifications_none_rounded,
                        size: 36,
                        color: AppColors.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No updates yet',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: heading,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'You will see approval and feedback updates for your centers here.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: muted,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...items.map((item) {
                  final dateText = item.createdAt != null
                      ? DateFormat('d MMM · h:mm a')
                          .format(item.createdAt!.toLocal())
                      : '';
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      color: item.isRead
                          ? card
                          : (AppColors.isDark(context)
                              ? AppColors.darkSurface
                              : AppColors.mintSurface.withValues(alpha: 0.45)),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  _iconForType(item.type),
                                  size: 18,
                                  color: _colorForType(item.type),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    item.title,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: heading,
                                    ),
                                  ),
                                ),
                                if (!item.isRead)
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: AppColors.primary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              item.message,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.4,
                                color: muted,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  dateText,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: muted,
                                  ),
                                ),
                                if (item.centerId != null)
                                  TextButton(
                                    onPressed: () =>
                                        _openCenterFromNotification(item),
                                    child: const Text('View center'),
                                  ),
                              ],
                            ),
                          ],
                        ),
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
