import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/givepoint_logo.dart';
import '../../widgets/gradient_button.dart';
import '../shared/terms_screen.dart';

class GoogleRoleSelectionScreen extends StatefulWidget {
  const GoogleRoleSelectionScreen({super.key});

  @override
  State<GoogleRoleSelectionScreen> createState() =>
      _GoogleRoleSelectionScreenState();
}

class _GoogleRoleSelectionScreenState extends State<GoogleRoleSelectionScreen> {
  UserRole _selectedRole = UserRole.donor;
  bool _acceptedTerms = false;
  String? _termsError;

  Future<void> _complete() async {
    if (!_acceptedTerms) {
      setState(() {
        _termsError = 'Please agree to the Terms & Conditions to continue.';
      });
      return;
    }
    setState(() => _termsError = null);
    await context.read<AuthProvider>().completeGoogleRole(role: _selectedRole);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final pending = auth.pendingGoogleSignIn;
    final bg = AppColors.cardOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final border = AppColors.borderOf(context);

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: bg,
        leading: IconButton(
          icon: const Icon(Icons.chevron_left_rounded, size: 28),
          onPressed: () {
            auth.cancelPendingGoogleSignIn();
            context.go('/signin');
          },
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GivePointLogo(fontSize: 19),
              const SizedBox(height: 22),
              Text(
                'Choose your role.',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: heading,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                pending != null
                    ? 'Signed in with Google as ${pending.email}. Select how you want to use GivePoint before continuing.'
                    : 'Select whether you are joining GivePoint as a Donor or a Charity Organization.',
                style: TextStyle(fontSize: 14.5, height: 1.4, color: muted),
              ),
              const SizedBox(height: 24),
              _GoogleRoleCard(
                icon: Icons.favorite_rounded,
                title: 'Donor',
                subtitle:
                    'Find nearby donation centers in Davao City, filter by needed supplies, track routes, and save favorites.',
                selected: _selectedRole == UserRole.donor,
                onTap: () => setState(() => _selectedRole = UserRole.donor),
              ),
              const SizedBox(height: 12),
              _GoogleRoleCard(
                icon: Icons.storefront_rounded,
                title: 'Charity Organization',
                subtitle:
                    'Register barangays, schools, medical desks, pet shelters, or community centers and manage needed items.',
                selected: _selectedRole == UserRole.organization,
                onTap: () =>
                    setState(() => _selectedRole = UserRole.organization),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: AppColors.backgroundOf(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _termsError != null ? AppColors.danger : border,
                  ),
                ),
                child: Row(
                  children: [
                    Checkbox(
                      value: _acceptedTerms,
                      activeColor: AppColors.primary,
                      onChanged: (v) {
                        setState(() {
                          _acceptedTerms = v ?? false;
                          if (_acceptedTerms) _termsError = null;
                        });
                      },
                    ),
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'I agree to the ',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: AppColors.textPrimaryOf(context),
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const TermsScreen(),
                                ),
                              );
                            },
                            child: const Text(
                              'Terms & Conditions',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (_termsError != null) ...[
                const SizedBox(height: 8),
                Text(
                  _termsError!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (auth.errorMessage != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSurfaceOf(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    auth.errorMessage!,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              GradientButton(
                label: 'Continue to GivePoint',
                trailingIcon: Icons.arrow_forward_rounded,
                isLoading: auth.isLoading,
                onPressed: _complete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoogleRoleCard extends StatelessWidget {
  const _GoogleRoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: selected ? AppColors.softSurfaceGradientOf(context) : null,
          color: selected ? null : AppColors.cardOf(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.primary : border,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: selected ? AppColors.primaryGradient : null,
                color: selected ? null : AppColors.mintSurfaceOf(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                icon,
                color: selected ? Colors.white : AppColors.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: heading,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 13, height: 1.4, color: muted),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? AppColors.primary : muted,
            ),
          ],
        ),
      ),
    );
  }
}
