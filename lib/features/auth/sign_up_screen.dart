import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/gradient_button.dart';
import '../shared/terms_screen.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  // Only Donor or Organization can ever be chosen at sign-up (never Admin).
  UserRole _selectedRole = UserRole.donor;
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _acceptedTerms = false;
  String? _termsError;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    auth.clearError();
    final formValid = _formKey.currentState?.validate() ?? false;
    if (!_acceptedTerms) {
      setState(() {
        _termsError = 'Please agree to the Terms & Conditions to continue.';
      });
      return;
    }
    setState(() => _termsError = null);
    if (!formValid) {
      return;
    }

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final otpResult = await auth.sendSignUpOtp(name: name, email: email);
    if (!mounted || otpResult == null) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _EmailOtpDialog(
        name: name,
        email: email,
        password: _passwordController.text,
        confirmPassword: _confirmController.text,
        role: _selectedRole,
        initialOtpResult: otpResult,
      ),
    );
  }

  Future<void> _continueWithGoogle() async {
    if (!_acceptedTerms) {
      setState(() {
        _termsError = 'Please agree to the Terms & Conditions to continue.';
      });
      return;
    }
    setState(() => _termsError = null);
    await context.read<AuthProvider>().startGoogleSignIn(
          preferredRole: _selectedRole,
        );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final emailServerError = auth.fieldError('email');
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
            auth.clearError();
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/welcome');
            }
          },
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Make room for good.',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: heading,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Join the Davao City giving community.',
                  style: TextStyle(fontSize: 15, color: muted),
                ),
                const SizedBox(height: 22),
                Text(
                  "I'm joining as a",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: heading,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _RoleChoiceCard(
                        icon: Icons.favorite_border_rounded,
                        label: 'Donor',
                        selected: _selectedRole == UserRole.donor,
                        onTap: () =>
                            setState(() => _selectedRole = UserRole.donor),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _RoleChoiceCard(
                        icon: Icons.storefront_outlined,
                        label: 'Organization',
                        selected: _selectedRole == UserRole.organization,
                        onTap: () => setState(
                            () => _selectedRole = UserRole.organization),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Full name',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: heading,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => auth.clearError(),
                  decoration: InputDecoration(
                    hintText: 'Maria Santos',
                    errorText: auth.fieldError('name'),
                  ),
                  validator: (v) =>
                      Validators.requiredField(v, label: 'Full name'),
                ),
                const SizedBox(height: 14),
                Text(
                  'Email address',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: heading,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => auth.clearError(),
                  decoration: InputDecoration(
                    hintText: 'you@example.com',
                    errorText: emailServerError,
                  ),
                  validator: Validators.email,
                ),
                const SizedBox(height: 14),
                Text(
                  'Password',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: heading,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => auth.clearError(),
                  decoration: InputDecoration(
                    hintText: 'At least 8 characters',
                    errorText: auth.fieldError('password'),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: muted,
                      ),
                      onPressed: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                    ),
                  ),
                  validator: Validators.password,
                ),
                const SizedBox(height: 14),
                Text(
                  'Confirm password',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: heading,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _confirmController,
                  obscureText: _obscureConfirm,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    hintText: 'Re-enter your password',
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirm
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        color: muted,
                      ),
                      onPressed: () {
                        setState(() => _obscureConfirm = !_obscureConfirm);
                      },
                    ),
                  ),
                  validator: (v) =>
                      Validators.confirmPassword(v, _passwordController.text),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                        key: const Key('terms_checkbox'),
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
                                fontSize: 13,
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
                                  fontSize: 13,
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
                if (auth.errorMessage != null &&
                    auth.fieldError('name') == null &&
                    auth.fieldError('email') == null &&
                    auth.fieldError('password') == null) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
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
                const SizedBox(height: 20),
                GradientButton(
                  label: 'Create account',
                  trailingIcon: Icons.arrow_forward_rounded,
                  isLoading: auth.isLoading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 16),
                const OrContinueWithDivider(),
                const SizedBox(height: 16),
                GoogleSignInButton(
                  isLoading: auth.isLoading,
                  onPressed: _continueWithGoogle,
                ),
                const SizedBox(height: 14),
                Center(
                  child: TextButton(
                    onPressed: () {
                      auth.clearError();
                      context.pushReplacement('/signin');
                    },
                    child: Text.rich(
                      TextSpan(
                        text: 'Already have an account? ',
                        style: TextStyle(color: muted),
                        children: const [
                          TextSpan(
                            text: 'Sign in',
                            style: TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleChoiceCard extends StatelessWidget {
  const _RoleChoiceCard({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.textPrimaryOf(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          gradient: selected ? AppColors.softSurfaceGradientOf(context) : null,
          color: selected ? null : AppColors.cardOf(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.borderOf(context),
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? AppColors.primary : textPrimary,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.primary : textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmailOtpDialog extends StatefulWidget {
  const _EmailOtpDialog({
    required this.name,
    required this.email,
    required this.password,
    required this.confirmPassword,
    required this.role,
    required this.initialOtpResult,
  });

  final String name;
  final String email;
  final String password;
  final String confirmPassword;
  final UserRole role;
  final OtpSendResult initialOtpResult;

  @override
  State<_EmailOtpDialog> createState() => _EmailOtpDialogState();
}

class _EmailOtpDialogState extends State<_EmailOtpDialog> {
  final _codeController = TextEditingController();
  late OtpSendResult _otpResult;
  String? _inlineError;
  bool _isVerifying = false;
  bool _isResending = false;
  int _resendCooldown = 30;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    _otpResult = widget.initialOtpResult;
    _startCooldown();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _codeController.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _resendCooldown = 30);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendCooldown <= 1) {
        t.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown--);
      }
    });
  }

  Future<void> _resendCode() async {
    if (_isResending || _resendCooldown > 0) return;
    setState(() {
      _isResending = true;
      _inlineError = null;
    });
    final auth = context.read<AuthProvider>();
    final res = await auth.sendSignUpOtp(
      name: widget.name,
      email: widget.email,
    );
    if (!mounted) return;
    setState(() {
      _isResending = false;
      if (res != null) {
        _otpResult = res;
      } else {
        _inlineError = auth.errorMessage ?? 'Unable to resend code right now.';
      }
    });
    if (res != null) {
      _startCooldown();
    }
  }

  Future<void> _verifyAndRegister() async {
    final code = _codeController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() => _inlineError = 'Enter the 6-digit verification code.');
      return;
    }

    setState(() {
      _isVerifying = true;
      _inlineError = null;
    });

    final auth = context.read<AuthProvider>();
    final ok = await auth.signUp(
      name: widget.name,
      email: widget.email,
      password: widget.password,
      passwordConfirmation: widget.confirmPassword,
      role: widget.role,
      otpCode: code,
    );
    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        _isVerifying = false;
        _inlineError = auth.fieldError('otp_code') ??
            auth.errorMessage ??
            'Verification failed. Please check the code.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final card = AppColors.cardOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    return Dialog(
      backgroundColor: card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.mintSurfaceOf(context),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.mark_email_read_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Verify your email',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: heading,
                          ),
                        ),
                        Text(
                          widget.email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                _otpResult.isPreview
                    ? 'Enter the 6-digit verification code below to finish setting up your GivePoint account.'
                    : 'We sent a 6-digit verification code to your email. Check your inbox (or spam folder) and enter it below.',
                style: TextStyle(fontSize: 13.5, color: muted, height: 1.4),
              ),
              if (_otpResult.isPreview) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.warningSurfaceOf(context),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        size: 18,
                        color: AppColors.warning,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'SMTP preview code: ${_otpResult.previewCode}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: heading,
                          ),
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () {
                          setState(() {
                            _codeController.text = _otpResult.previewCode ?? '';
                            _inlineError = null;
                          });
                        },
                        child: const Text('Use code'),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              TextField(
                controller: _codeController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 8,
                  color: heading,
                ),
                onChanged: (_) {
                  if (_inlineError != null) {
                    setState(() => _inlineError = null);
                  }
                },
                onSubmitted: (_) => _verifyAndRegister(),
                decoration: InputDecoration(
                  hintText: '000000',
                  counterText: '',
                  errorText: _inlineError,
                ),
              ),
              const SizedBox(height: 16),
              GradientButton(
                label: 'Verify & create account',
                icon: Icons.verified_outlined,
                isLoading: _isVerifying,
                onPressed: _isVerifying ? null : _verifyAndRegister,
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _isVerifying
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Back'),
                  ),
                  TextButton(
                    onPressed: (_resendCooldown > 0 || _isResending)
                        ? null
                        : _resendCode,
                    child: Text(
                      _resendCooldown > 0
                          ? 'Resend in ${_resendCooldown}s'
                          : (_isResending ? 'Sending...' : 'Resend code'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
