import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/network/api_client.dart';
import '../core/theme/app_theme.dart';
import '../features/shared/upgrade_plan_screen.dart';
import '../models/billing_models.dart';
import '../providers/auth_provider.dart';
import '../services/billing_service.dart';

class SponsorAdBanner extends StatefulWidget {
  const SponsorAdBanner({
    super.key,
    this.preferredIndex = 0,
    this.compact = false,
  });

  final int preferredIndex;
  final bool compact;

  static void invalidateCache() {
    _SponsorAdBannerState._cachedAds = null;
    _SponsorAdBannerState._cachedAt = null;
  }

  @override
  State<SponsorAdBanner> createState() => _SponsorAdBannerState();
}

class _SponsorAdBannerState extends State<SponsorAdBanner> {
  static List<SponsorAdModel>? _cachedAds;
  static DateTime? _cachedAt;
  static const Duration _cacheTtl = Duration(minutes: 3);
  SponsorAdModel? _ad;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAd());
  }

  Future<void> _loadAd() async {
    if (!mounted) return;
    AuthProvider? auth;
    ApiClient? api;
    try {
      auth = context.read<AuthProvider>();
      api = context.read<ApiClient>();
    } on ProviderNotFoundException {
      return;
    }
    if (auth.user?.isAdFree == true) return;

    final isCacheFresh = _cachedAds != null &&
        _cachedAt != null &&
        DateTime.now().difference(_cachedAt!) < _cacheTtl;
    if (isCacheFresh && _cachedAds!.isNotEmpty) {
      setState(() {
        _ad = _cachedAds![widget.preferredIndex % _cachedAds!.length];
      });
      return;
    }

    final ads = await BillingService(apiClient: api).fetchSponsorAds();
    if (!mounted) return;
    _cachedAds = ads;
    _cachedAt = DateTime.now();
    if (ads.isNotEmpty) {
      setState(() {
        _ad = ads[widget.preferredIndex % ads.length];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    AuthProvider? auth;
    try {
      auth = context.watch<AuthProvider>();
    } on ProviderNotFoundException {
      return const SizedBox.shrink();
    }

    // Subscribers (Partner Plus / Organization Pro) & Admins see ZERO ads.
    if (auth.user?.isAdFree == true) {
      return const SizedBox.shrink();
    }

    final ad = _ad;
    if (ad == null) return const SizedBox.shrink();

    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(widget.compact ? 12 : 14),
      decoration: BoxDecoration(
        color: card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.warningSurfaceOf(context),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  ad.badgeText,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.warning,
                  ),
                ),
              ),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const UpgradePlanScreen(),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    'Go ad-free',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            ad.headline,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: heading,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            ad.description,
            style: TextStyle(fontSize: 12.5, color: muted, height: 1.35),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  ad.sponsorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: muted,
                  ),
                ),
              ),
              if (ad.targetUrl.trim().isNotEmpty)
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () async {
                    final uri = Uri.tryParse(ad.targetUrl.trim());
                    final validWeb = uri != null &&
                        (uri.scheme == 'http' || uri.scheme == 'https') &&
                        uri.host.isNotEmpty;
                    if (!validWeb) return;
                    try {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    } catch (_) {
                      // Ignore invalid or unlaunchable external links.
                    }
                  },
                  icon: const Icon(Icons.open_in_new_rounded, size: 14),
                  label: Text(
                    ad.ctaLabel,
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
