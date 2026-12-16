import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_messages.dart';
import '../../core/theme/app_theme.dart';
import '../../models/user.dart';
import '../../providers/admin_provider.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/error_retry_view.dart';
import '../../widgets/status_badge.dart';

class UsersManagementScreen extends StatefulWidget {
  const UsersManagementScreen({super.key});

  @override
  State<UsersManagementScreen> createState() => _UsersManagementScreenState();
}

class _UsersManagementScreenState extends State<UsersManagementScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AdminProvider>().loadUsers();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(AdminProvider provider, String q) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        provider.loadUsers(query: q.trim());
      }
    });
  }

  int? _currentUserId(BuildContext context) {
    try {
      return context.read<AuthProvider>().user?.id;
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _handleSuspendOrReactivate(UserModel user) async {
    if (user.id == _currentUserId(context)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppMessages.cannotChangeOwnAccount)),
      );
      return;
    }

    final provider = context.read<AdminProvider>();
    final updated = user.isActive
        ? await provider.suspendUser(user.id)
        : await provider.reactivateUser(user.id);

    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            updated != null
                ? (updated.isActive
                    ? '${user.name} reactivated.'
                    : '${user.name} suspended.')
                : (provider.actionError ?? 'Unable to update user.'),
          ),
        ),
      );
  }

  Future<void> _confirmDelete(UserModel user) async {
    if (user.id == _currentUserId(context)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text(AppMessages.cannotChangeOwnAccount)),
        );
      return;
    }

    final confirmed = await showGivePointConfirmDialog(
      context: context,
      icon: Icons.delete_outline_rounded,
      title: 'Delete this account?',
      message:
          '${user.name} will lose access to GivePoint. This action is permanent and cannot be reversed.',
      confirmLabel: 'Delete account',
      cancelLabel: 'Cancel',
    );

    if (!mounted) return;
    if (!confirmed) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text(AppMessages.actionCancelled)),
        );
      return;
    }

    final provider = context.read<AdminProvider>();
    final ok = await provider.deleteUser(user.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? '${user.name} deleted.'
                : (provider.actionError ?? 'Unable to delete account.'),
          ),
        ),
      );
  }

  String _roleLabel(UserRole role) {
    switch (role) {
      case UserRole.donor:
        return 'Donor';
      case UserRole.organization:
        return 'Organization';
      case UserRole.admin:
        return 'Admin';
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();
    final currentAdminId = _currentUserId(context);
    final users = provider.users;
    final bg = AppColors.backgroundOf(context);
    final heading = AppColors.headingOf(context);
    final textPrimary = AppColors.textPrimaryOf(context);
    final muted = AppColors.textMutedOf(context);
    final mint = AppColors.mintSurfaceOf(context);

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Manage users',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: heading,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${users.length} ${users.length == 1 ? 'account' : 'accounts'} · Manage access responsibly.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (q) {
                      _debounce?.cancel();
                      provider.loadUsers(query: q.trim());
                    },
                    onChanged: (q) => _onSearchChanged(provider, q),
                    decoration: InputDecoration(
                      hintText: 'Search name or email',
                      prefixIcon: IconButton(
                        tooltip: 'Search users',
                        onPressed: () => provider.loadUsers(
                          query: _searchController.text,
                        ),
                        icon: Icon(
                          Icons.search_rounded,
                          color: muted,
                        ),
                      ),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                                provider.loadUsers(query: '');
                              },
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final entry in const [
                        ('all', 'All roles'),
                        ('donor', 'Donor'),
                        ('organization', 'Organization'),
                      ])
                        ChoiceChip(
                          label: Text(entry.$2),
                          selected: provider.userRoleFilter == entry.$1,
                          selectedColor: AppColors.primary,
                          backgroundColor: mint,
                          labelStyle: TextStyle(
                            color: provider.userRoleFilter == entry.$1
                                ? Colors.white
                                : heading,
                            fontWeight: FontWeight.w600,
                          ),
                          onSelected: (_) =>
                              provider.loadUsers(role: entry.$1),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => provider.loadUsers(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  children: [
                    if (provider.isLoadingUsers && users.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (provider.usersError != null && users.isEmpty)
                      ErrorRetryView(
                        title: 'Unable to load users',
                        message: provider.usersError!,
                        onRetry: () => provider.loadUsers(),
                      )
                    else ...[
                      if (users.isEmpty)
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: mint,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            'No user accounts match the current filter.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: muted),
                          ),
                        ),
                      ...users.map((user) {
                        final isOwnAdmin = user.id == currentAdminId;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          user.name,
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w700,
                                            color: heading,
                                          ),
                                        ),
                                      ),
                                      StatusBadge.fromStatus(user.status),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    user.email,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: muted,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      Text(
                                        _roleLabel(user.role),
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: textPrimary,
                                        ),
                                      ),
                                      const Spacer(),
                                      if (!isOwnAdmin) ...[
                                        TextButton(
                                          style: TextButton.styleFrom(
                                            foregroundColor: user.isActive
                                                ? AppColors.warning
                                                : AppColors.primary,
                                          ),
                                          onPressed: () =>
                                              _handleSuspendOrReactivate(user),
                                          child: Text(
                                            user.isActive
                                                ? 'Suspend'
                                                : 'Reactivate',
                                          ),
                                        ),
                                        TextButton(
                                          style: TextButton.styleFrom(
                                            foregroundColor: AppColors.danger,
                                          ),
                                          onPressed: () => _confirmDelete(user),
                                          child: const Text('Delete'),
                                        ),
                                      ] else
                                        const Text(
                                          'Protected',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primary,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: mint,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.verified_user_outlined,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Your admin account · Protected',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: heading,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    AppMessages.cannotChangeOwnAccount,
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
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
