import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_theme.dart';
import '../features/shared/edit_profile_screen.dart';
import '../features/shared/terms_screen.dart';
import '../features/shared/upgrade_plan_screen.dart';
import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import 'confirm_dialog.dart';
import 'donor_impact_card.dart';
import 'sponsor_ad_banner.dart';
import 'status_badge.dart';
import 'support_givepoint_sheet.dart';
import 'user_avatar.dart';

class AccountTab extends StatelessWidget {
  const AccountTab({super.key});

  String _roleLabel(UserRole role) {
    switch (role) {
      case UserRole.donor:
        return 'Donor';
      case UserRole.organization:
        return 'Charity Organization Representative';
      case UserRole.admin:
        return 'Administrator';
    }
  }

  ThemeProvider? _tryWatchTheme(BuildContext context) {
    try {
      return context.watch<ThemeProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final themeProvider = _tryWatchTheme(context);
    final user = auth.user;
    if (user == null) {
      return const SizedBox.shrink();
    }

    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final textPrimary = AppColors.textPrimaryOf(context);
    final muted = AppColors.textMutedOf(context);
    final isDark = themeProvider?.isDarkMode ?? AppColors.isDark(context);

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          await context.read<AuthProvider>().refreshProfileSilently();
          DonorImpactCard.notifyChanged();
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Account & Settings',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: heading,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Manage your profile, plan, appearance, and terms.',
              style: TextStyle(fontSize: 14, color: muted),
            ),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: AppColors.heroGradient,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      UserAvatar(
                        name: user.name,
                        avatarUrl: user.avatarUrl,
                        radius: 28,
                        onDarkSurface: true,
                        showEditBadge: true,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const EditProfileScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                color: Color(0xFFD2EFE0),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge.fromStatus(user.status),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Divider(color: Colors.white.withValues(alpha: 0.18)),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ROLE',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.7,
                                color: Color(0xFFBDF5D3),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _roleLabel(user.role),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                height: 1.25,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.16),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          minimumSize: const Size(0, 38),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const EditProfileScreen(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text(
                          'Edit profile',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            if (user.role == UserRole.donor) const DonorImpactCard(),
            Text(
              'Settings',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: heading,
              ),
            ),
            const SizedBox(height: 10),
            Material(
              color: card,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: border),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  if (themeProvider != null) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                isDark
                                    ? Icons.dark_mode_rounded
                                    : Icons.light_mode_rounded,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Appearance',
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: textPrimary,
                                      ),
                                    ),
                                    Text(
                                      isDark
                                          ? 'Dark mode is active'
                                          : 'Light mode is active',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SegmentedButton<ThemeMode>(
                            segments: const [
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.light,
                                icon: Icon(Icons.light_mode_outlined, size: 17),
                                label: Text('Light mode'),
                              ),
                              ButtonSegment<ThemeMode>(
                                value: ThemeMode.dark,
                                icon: Icon(Icons.dark_mode_outlined, size: 17),
                                label: Text('Dark mode'),
                              ),
                            ],
                            selected: {
                              isDark ? ThemeMode.dark : ThemeMode.light,
                            },
                            onSelectionChanged: (selection) {
                              if (selection.isNotEmpty) {
                                themeProvider.setThemeMode(selection.first);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: border),
                  ],
                  if (user.role != UserRole.admin) ...[
                    ListTile(
                      leading: const Icon(
                        Icons.workspace_premium_outlined,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        'Plan & Subscription · ${user.subscriptionPlanLabel}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        user.isPaidPlan
                            ? 'Ad-free · Up to ${user.maxCenters >= 999 ? 'unlimited' : user.maxCenters} centers'
                            : 'Upgrade via GCash to remove ads & add multiple centers',
                        style: TextStyle(fontSize: 12.5, color: muted),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: muted),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const UpgradePlanScreen(),
                          ),
                        );
                      },
                    ),
                    Divider(height: 1, color: border),
                    ListTile(
                      leading: const Icon(
                        Icons.favorite_outline_rounded,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        'Support GivePoint (GCash Tip)',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Optional ₱20 / ₱50 / ₱100 tip to keep GivePoint free',
                        style: TextStyle(fontSize: 12.5, color: muted),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: muted),
                      onTap: () => showSupportGivePointSheet(context),
                    ),
                    Divider(height: 1, color: border),
                  ],
                  ListTile(
                    leading: const Icon(
                      Icons.manage_accounts_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'Edit profile & password',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      'Update display name, avatar photo, or password',
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    trailing: Icon(Icons.chevron_right_rounded, color: muted),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const EditProfileScreen(),
                        ),
                      );
                    },
                  ),
                  Divider(height: 1, color: border),
                  ListTile(
                    leading: const Icon(
                      Icons.description_outlined,
                      color: AppColors.primary,
                    ),
                    title: Text(
                      'Terms & Conditions',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      'Usage rules, proof verification & privacy',
                      style: TextStyle(fontSize: 12.5, color: muted),
                    ),
                    trailing: Icon(Icons.chevron_right_rounded, color: muted),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const TermsScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const SponsorAdBanner(preferredIndex: 1, compact: true),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: AppColors.softSurfaceGradientOf(context),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.mintBorderOf(context)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Passwords are securely hashed and permissions are enforced on the GivePoint server.',
                      style: TextStyle(fontSize: 13, color: heading),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: BorderSide(color: border),
              ),
              onPressed: () async {
                final confirmed = await showGivePointConfirmDialog(
                  context: context,
                  icon: Icons.logout_rounded,
                  title: 'Sign out?',
                  message:
                      'You will need to sign in again to access GivePoint.',
                  confirmLabel: 'Sign out',
                  cancelLabel: 'Stay signed in',
                );
                if (confirmed && context.mounted) {
                  await context.read<AuthProvider>().signOut();
                }
              },
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Sign out'),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
