import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/network/api_client.dart';
import '../core/theme/app_theme.dart';
import '../models/billing_models.dart';
import '../services/billing_service.dart';
import 'shimmer_skeleton.dart';

class DonorImpactCard extends StatefulWidget {
  const DonorImpactCard({super.key});

  static final ValueNotifier<int> _refreshNotifier = ValueNotifier<int>(0);

  static void notifyChanged() {
    _refreshNotifier.value = _refreshNotifier.value + 1;
  }

  @override
  State<DonorImpactCard> createState() => _DonorImpactCardState();
}

class _DonorImpactCardState extends State<DonorImpactCard> {
  DonorImpactModel? _impact;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    DonorImpactCard._refreshNotifier.addListener(_onExternalRefresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    DonorImpactCard._refreshNotifier.removeListener(_onExternalRefresh);
    super.dispose();
  }

  void _onExternalRefresh() {
    if (mounted) _load();
  }

  Future<void> _load() async {
    ApiClient? api;
    try {
      api = context.read<ApiClient>();
    } on ProviderNotFoundException {
      return;
    }
    setState(() => _loading = true);
    try {
      final data = await BillingService(apiClient: api).fetchDonorImpact();
      if (mounted) {
        setState(() {
          _impact = data;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  IconData _badgeIcon(String code) {
    switch (code) {
      case 'first_drop':
        return Icons.volunteer_activism_rounded;
      case 'davao_helper':
        return Icons.favorite_rounded;
      case 'community_hero':
        return Icons.emoji_events_rounded;
      case 'trusted_reviewer':
        return Icons.star_rounded;
      case 'givepoint_supporter':
        return Icons.workspace_premium_rounded;
      default:
        return Icons.verified_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final mint = AppColors.mintSurfaceOf(context);

    if (_loading && _impact == null) {
      return Container(
        margin: const EdgeInsets.only(bottom: 18),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: border),
        ),
        child: const ShimmerScope(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ShimmerBox(width: 140, height: 16),
              SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: ShimmerBox(height: 54)),
                  SizedBox(width: 8),
                  Expanded(child: ShimmerBox(height: 54)),
                  SizedBox(width: 8),
                  Expanded(child: ShimmerBox(height: 54)),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final impact = _impact;
    if (impact == null) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 18),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: mint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.primary,
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'My Giving Impact',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: heading,
                      ),
                    ),
                    Text(
                      'Verified donations across Davao City',
                      style: TextStyle(fontSize: 12, color: muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Copy Thank-You summary',
                icon: const Icon(
                  Icons.share_outlined,
                  size: 19,
                  color: AppColors.primary,
                ),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  final summary =
                      'My GivePoint Davao Impact: ${impact.completedDonations} verified donations, '
                      '${impact.totalItemsDonated} item categories shared across ${impact.centersHelped} Davao donation centers! '
                      '#GivePointDavao';
                  Clipboard.setData(ClipboardData(text: summary));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Copied your Giving Impact card to clipboard!'),
                    ),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _StatTile(
                value: '${impact.completedDonations}',
                label: 'Donations',
                mint: mint,
                heading: heading,
                muted: muted,
              ),
              const SizedBox(width: 8),
              _StatTile(
                value: '${impact.totalItemsDonated}',
                label: 'Items given',
                mint: mint,
                heading: heading,
                muted: muted,
              ),
              const SizedBox(width: 8),
              _StatTile(
                value: '${impact.centersHelped}',
                label: 'Centers',
                mint: mint,
                heading: heading,
                muted: muted,
              ),
            ],
          ),
          if (impact.badges.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'GIVING BADGES',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: muted,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: impact.badges.map((badge) {
                return Tooltip(
                  message: badge.description,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: badge.unlocked
                          ? AppColors.primary.withValues(alpha: 0.14)
                          : AppColors.neutralSurfaceOf(context),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: badge.unlocked
                            ? AppColors.primary.withValues(alpha: 0.4)
                            : border,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _badgeIcon(badge.code),
                          size: 14,
                          color: badge.unlocked ? AppColors.primary : muted,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          badge.title,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: badge.unlocked ? heading : muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.value,
    required this.label,
    required this.mint,
    required this.heading,
    required this.muted,
  });

  final String value;
  final String label;
  final Color mint;
  final Color heading;
  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: mint,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
