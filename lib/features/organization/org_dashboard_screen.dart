import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_messages.dart';
import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../models/center_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/org_centers_provider.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/error_retry_view.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/shimmer_skeleton.dart';
import '../../widgets/sponsor_ad_banner.dart';
import '../../widgets/status_badge.dart';
import '../shared/upgrade_plan_screen.dart';
import 'center_form_screen.dart';
import 'org_analytics_screen.dart';
import 'registration_status_screen.dart';

class OrgDashboardScreen extends StatefulWidget {
  const OrgDashboardScreen({super.key, this.tileLayerOverride});

  final Widget? tileLayerOverride;

  @override
  State<OrgDashboardScreen> createState() => _OrgDashboardScreenState();
}

class _OrgDashboardScreenState extends State<OrgDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<OrgCentersProvider>().loadCenters();
    });
  }

  bool _hasLiveApiClient(BuildContext context) {
    try {
      context.read<ApiClient>();
      return true;
    } on ProviderNotFoundException {
      return false;
    }
  }

  Future<void> _openCreateForm() async {
    final user = context.read<AuthProvider>().user;
    final centers = context.read<OrgCentersProvider>().centers;
    final usedSlots = centers
        .where((c) => c.registrationStatus != 'rejected')
        .length;
    if (_hasLiveApiClient(context) &&
        user != null &&
        usedSlots >= user.maxCenters) {
      final msg = user.subscriptionPlan == 'free'
          ? 'Your Free plan includes 1 donation center ($usedSlots/${user.maxCenters} used). Upgrade to Partner Plus (₱499/mo) or Organization Pro (₱999/mo) to add more centers and remove ads.'
          : 'Your Partner Plus plan includes up to 5 centers ($usedSlots/${user.maxCenters} used). Upgrade to Organization Pro (₱999/mo) for unlimited centers.';
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => UpgradePlanScreen(limitBannerMessage: msg),
        ),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CenterFormScreen(
          tileLayerOverride: widget.tileLayerOverride,
        ),
      ),
    );
  }

  Future<void> _openEditForm(CenterModel center) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CenterFormScreen(
          existingCenter: center,
          tileLayerOverride: widget.tileLayerOverride,
        ),
      ),
    );
  }

  void _openStatus(CenterModel center) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RegistrationStatusScreen(
          centerId: center.id,
          initialCenter: center,
          tileLayerOverride: widget.tileLayerOverride,
        ),
      ),
    );
  }

  Future<void> _confirmDeactivate(CenterModel center) async {
    final confirmed = await showGivePointConfirmDialog(
      context: context,
      icon: Icons.pause_rounded,
      title: 'Pause this center?',
      message:
          '${center.name} will be hidden from donors. Its registration and details will be kept.',
      confirmLabel: 'Deactivate center',
      cancelLabel: 'Keep center active',
    );

    if (!mounted) return;
    if (!confirmed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppMessages.actionCancelled)),
      );
      return;
    }

    final provider = context.read<OrgCentersProvider>();
    final updated = await provider.deactivateCenter(center.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          updated != null
              ? '${center.name} has been deactivated.'
              : (provider.submitError ?? 'Unable to deactivate center.'),
        ),
      ),
    );
  }

  String _subtitleForCenter(CenterModel center) {
    if (!center.isActive) {
      return '${center.barangay} · Hidden from donors';
    }
    switch (center.registrationStatus) {
      case 'approved':
        return '${center.barangay} · Visible to donors';
      case 'rejected':
        return '${center.barangay} · Update required';
      case 'pending':
      default:
        return '${center.barangay} · Awaiting review';
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final provider = context.watch<OrgCentersProvider>();
    final centers = provider.centers;
    final bg = AppColors.backgroundOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final mint = AppColors.mintSurfaceOf(context);
    final border = AppColors.borderOf(context);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => provider.loadCenters(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              const Text(
                'ORGANIZATION SPACE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Good starts here.',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: heading,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                auth.user?.name ?? 'Organization Representative',
                style: TextStyle(
                  fontSize: 14,
                  color: muted,
                ),
              ),
              const SizedBox(height: 14),
              if (auth.user != null) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const UpgradePlanScreen(),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cardOf(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.workspace_premium_rounded,
                          size: 20,
                          color: auth.user!.isPaidPlan
                              ? AppColors.primary
                              : AppColors.warning,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${auth.user!.subscriptionPlanLabel} Plan${auth.user!.isAdFree ? ' · Ad-Free' : ''}',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: heading,
                                ),
                              ),
                              Text(
                                auth.user!.maxCenters >= 999
                                    ? '${centers.where((c) => c.registrationStatus != 'rejected').length} centers · Unlimited slots'
                                    : '${centers.where((c) => c.registrationStatus != 'rejected').length} / ${auth.user!.maxCenters} center ${auth.user!.maxCenters == 1 ? 'slot' : 'slots'} used',
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          auth.user!.isPaidPlan ? 'Manage' : 'Upgrade',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 2),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppColors.primary,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              GradientButton(
                onPressed: _openCreateForm,
                icon: Icons.add_rounded,
                label: 'Register a center',
              ),
              if (_hasLiveApiClient(context)) ...[
                const SizedBox(height: 12),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const OrgAnalyticsScreen(),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cardOf(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: mint,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.insights_rounded,
                            size: 20,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Insights & Transparency Report',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color: heading,
                                ),
                              ),
                              Text(
                                'Donation funnel, ratings & CSV impact export',
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, color: muted),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              const SponsorAdBanner(preferredIndex: 2, compact: true),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Your centers',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: heading,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${centers.length} ${centers.length == 1 ? 'location' : 'locations'}',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: muted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (provider.isLoading && centers.isEmpty)
                const CenterListSkeleton(itemCount: 3)
              else if (provider.errorMessage != null && centers.isEmpty)
                ErrorRetryView(
                  title: AppMessages.unableToLoadRegistrations,
                  message: AppMessages.connectionError,
                  onRetry: () => provider.loadCenters(),
                )
              else if (centers.isEmpty)
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: mint,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.storefront_outlined,
                        size: 36,
                        color: AppColors.primary,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No centers registered yet',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: heading,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Register your donation center with proof of legitimacy to appear on the donor map.',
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
                ...centers.map((center) {
                  final isApprovedActive =
                      center.registrationStatus == 'approved' &&
                          center.isActive;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _openStatus(center),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  StatusBadge.fromStatus(center.displayStatus),
                                  const SizedBox(width: 8),
                                  Text(
                                    isApprovedActive ? 'Manage' : 'View details',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: muted,
                                    ),
                                  ),
                                  const Spacer(),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 20,
                                    color: muted,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                center.name,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: heading,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                _subtitleForCenter(center),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: muted,
                                ),
                              ),
                              if (isApprovedActive) ...[
                                const SizedBox(height: 12),
                                Divider(color: border),
                                const SizedBox(height: 4),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () => _openEditForm(center),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Edit information'),
                                    ),
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.danger,
                                      ),
                                      onPressed: () =>
                                          _confirmDeactivate(center),
                                      child: const Text('Deactivate'),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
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
