import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/error_retry_view.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/user_avatar.dart';
import '../shared/edit_profile_screen.dart';
import '../shared/terms_screen.dart';
import 'admin_business_screen.dart';
import 'admin_complaints_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    super.key,
    required this.onNavigateTab,
  });

  final void Function(int tabIndex) onNavigateTab;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AdminProvider>().loadOverview();
    });
  }

  Future<void> _signOut() async {
    final confirmed = await showGivePointConfirmDialog(
      context: context,
      icon: Icons.logout_rounded,
      title: 'Sign out?',
      message: 'You will need to sign in again to access GivePoint Admin.',
      confirmLabel: 'Sign out',
      cancelLabel: 'Stay signed in',
    );
    if (confirmed && mounted) {
      await context.read<AuthProvider>().signOut();
    }
  }

  void _openSettings() {
    ThemeProvider? themeProvider;
    try {
      themeProvider = context.read<ThemeProvider>();
    } on ProviderNotFoundException {
      themeProvider = null;
    }
    AuthProvider? authProvider;
    try {
      authProvider = context.read<AuthProvider>();
    } on ProviderNotFoundException {
      authProvider = null;
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, _) {
            final isDark =
                themeProvider?.isDarkMode ?? AppColors.isDark(sheetCtx);
            final heading = AppColors.headingOf(sheetCtx);
            final muted = AppColors.textMutedOf(sheetCtx);
            final border = AppColors.borderOf(sheetCtx);
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 38,
                        height: 4,
                        decoration: BoxDecoration(
                          color: border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Settings',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: heading,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (themeProvider != null) ...[
                      Text(
                        'Appearance',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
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
                          onSelectionChanged: (sel) {
                            if (sel.isNotEmpty) {
                              themeProvider!.setThemeMode(sel.first);
                              Navigator.of(sheetCtx).pop();
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (authProvider?.user != null)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.manage_accounts_outlined,
                          color: AppColors.primary,
                        ),
                        title: Text(
                          'Edit profile & password',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: heading,
                          ),
                        ),
                        subtitle: Text(
                          'Update photo, display name, or password',
                          style: TextStyle(fontSize: 12.5, color: muted),
                        ),
                        trailing:
                            Icon(Icons.chevron_right_rounded, color: muted),
                        onTap: () {
                          Navigator.of(sheetCtx).pop();
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const EditProfileScreen(),
                            ),
                          );
                        },
                      ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.description_outlined,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        'Terms & Conditions',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: heading,
                        ),
                      ),
                      trailing: Icon(Icons.chevron_right_rounded, color: muted),
                      onTap: () {
                        Navigator.of(sheetCtx).pop();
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
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final adminProvider = context.watch<AdminProvider>();
    AuthProvider? authProvider;
    try {
      authProvider = context.watch<AuthProvider>();
    } on ProviderNotFoundException {
      authProvider = null;
    }
    final adminUser = authProvider?.user;
    final stats = adminProvider.overview;
    final bg = AppColors.backgroundOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () => adminProvider.loadOverview(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'GIVEPOINT ADMIN',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Keep good connected.',
                          style: TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.w800,
                            color: heading,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Review, verify, and keep Davao listings reliable.',
                          style: TextStyle(fontSize: 13.5, color: muted),
                        ),
                      ],
                    ),
                  ),
                  if (adminUser != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4, right: 2),
                      child: Tooltip(
                        message: 'Edit profile & password',
                        child: UserAvatar(
                          name: adminUser.name,
                          avatarUrl: adminUser.avatarUrl,
                          radius: 18,
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const EditProfileScreen(),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Settings & Theme',
                    onPressed: _openSettings,
                    icon: Icon(Icons.settings_outlined, color: muted),
                  ),
                  IconButton(
                    tooltip: 'Sign out',
                    onPressed: _signOut,
                    icon: Icon(Icons.logout_rounded, color: muted),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (adminProvider.overviewError != null &&
                  !adminProvider.isLoadingOverview) ...[
                ErrorRetryView(
                  title: 'Unable to load dashboard',
                  message: adminProvider.overviewError!,
                  onRetry: () => adminProvider.loadOverview(),
                ),
                const SizedBox(height: 16),
              ],
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: AppColors.heroGradient,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          stats.pendingRegistrations
                              .toString()
                              .padLeft(2, '0'),
                          style: const TextStyle(
                            fontSize: 38,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF9EE48A),
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Expanded(
                          child: Text(
                            'registrations\nneed your review',
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.25,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    GradientButton(
                      label: 'Open review queue',
                      icon: Icons.verified_outlined,
                      height: 48,
                      onPressed: () => widget.onNavigateTab(1),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      icon: Icons.storefront_outlined,
                      value: stats.totalListings.toString(),
                      label: 'Center listings',
                      onTap: () => widget.onNavigateTab(2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatCard(
                      icon: Icons.group_outlined,
                      value: stats.totalUsers.toString(),
                      label: 'User accounts',
                      onTap: () => widget.onNavigateTab(3),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                'Management',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: heading,
                ),
              ),
              const SizedBox(height: 12),
              _ManagementTile(
                icon: Icons.verified_outlined,
                title: 'Registration management',
                subtitle: 'Verify details and review proof',
                onTap: () => widget.onNavigateTab(1),
              ),
              const SizedBox(height: 10),
              _ManagementTile(
                icon: Icons.list_alt_rounded,
                title: 'Listing management',
                subtitle: 'Edit or remove center listings',
                onTap: () => widget.onNavigateTab(2),
              ),
              const SizedBox(height: 10),
              _ManagementTile(
                icon: Icons.group_outlined,
                title: 'User management',
                subtitle: 'Manage access and account status',
                onTap: () => widget.onNavigateTab(3),
              ),
              const SizedBox(height: 10),
              _ManagementTile(
                icon: Icons.map_outlined,
                title: 'Live Davao City map',
                subtitle: 'Track live GPS, inspect all pins & routes',
                onTap: () => widget.onNavigateTab(4),
              ),
              const SizedBox(height: 10),
              _ManagementTile(
                icon: Icons.flag_outlined,
                title: 'Donor complaints & reports',
                subtitle: 'Review and resolve center feedback issues',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AdminComplaintsScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              _ManagementTile(
                icon: Icons.payments_outlined,
                title: 'Revenue, sponsors & relief alerts',
                subtitle: 'PayMongo income, sponsor ads & Davao emergency banners',
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AdminBusinessScreen(),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.primary),
              const SizedBox(height: 12),
              Text(
                value,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: AppColors.headingOf(context),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.textMutedOf(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ManagementTile extends StatelessWidget {
  const _ManagementTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.mintSurfaceOf(context),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.primary),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.headingOf(context),
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            fontSize: 12.5,
            color: AppColors.textMutedOf(context),
          ),
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          color: AppColors.textMutedOf(context),
        ),
      ),
    );
  }
}
