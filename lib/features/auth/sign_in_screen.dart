import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../widgets/givepoint_logo.dart';
import '../../widgets/gradient_button.dart';
import '../shared/terms_screen.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isGoogleAction = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = context.read<AuthProvider>();
    auth.clearError();
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _isGoogleAction = false);
    await auth.signIn(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );
  }

  Future<void> _openForgotPasswordDialog() async {
    context.read<AuthProvider>().clearError();
    final resultEmail = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ForgotPasswordDialog(
        initialEmail: _emailController.text.trim(),
      ),
    );
    if (!mounted) return;
    context.read<AuthProvider>().clearError();
    if (resultEmail == null) return;
    _emailController.text = resultEmail;
    _passwordController.clear();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Password updated! You can now sign in with your new password.',
          ),
        ),
      );
  }

  Future<void> _continueWithGoogle() async {
    final chosenRole = await showModalBottomSheet<UserRole>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardOf(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => const _GoogleRolePrePickerSheet(),
    );
    if (chosenRole == null || !mounted) return;
    setState(() => _isGoogleAction = true);
    await context.read<AuthProvider>().startGoogleSignIn(
          preferredRole: chosenRole,
        );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final bg = AppColors.cardOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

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
                const GivePointLogo(fontSize: 19),
                const SizedBox(height: 22),
                Text(
                  'Welcome back.',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: heading,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Your next act of kindness starts here.',
                  style: TextStyle(fontSize: 15, color: muted),
                ),
                const SizedBox(height: 26),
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
                  decoration: const InputDecoration(
                    hintText: 'maria.santos@email.com',
                  ),
                  validator: Validators.email,
                ),
                const SizedBox(height: 16),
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
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => auth.clearError(),
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    hintText: 'Enter your password',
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
                  validator: (value) =>
                      Validators.requiredField(value, label: 'Password'),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: auth.isLoading ? null : _openForgotPasswordDialog,
                    child: const Text(
                      'Forgot password?',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                GradientButton(
                  label: 'Sign in',
                  trailingIcon: Icons.arrow_forward_rounded,
                  isLoading: auth.isLoading && !_isGoogleAction,
                  onPressed: auth.isLoading ? null : _submit,
                ),
                const SizedBox(height: 18),
                const OrContinueWithDivider(),
                const SizedBox(height: 18),
                GoogleSignInButton(
                  isLoading: auth.isLoading && _isGoogleAction,
                  onPressed: auth.isLoading ? null : _continueWithGoogle,
                ),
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
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'One account. The right space for donors, organizations, and administrators.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.35,
                            color: heading,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (auth.errorMessage != null) ...[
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
                const SizedBox(height: 18),
                Center(
                  child: TextButton(
                    onPressed: () {
                      auth.clearError();
                      context.pushReplacement('/signup');
                    },
                    child: Text.rich(
                      TextSpan(
                        text: 'New to GivePoint? ',
                        style: TextStyle(color: muted),
                        children: const [
                          TextSpan(
                            text: 'Create an account',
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
                Center(
                  child: TextButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const TermsScreen(),
                        ),
                      );
                    },
                    child: Text(
                      'Terms & Conditions',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: muted,
                        decoration: TextDecoration.underline,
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

class _GoogleRolePrePickerSheet extends StatefulWidget {
  const _GoogleRolePrePickerSheet();

  @override
  State<_GoogleRolePrePickerSheet> createState() =>
      _GoogleRolePrePickerSheetState();
}

class _GoogleRolePrePickerSheetState extends State<_GoogleRolePrePickerSheet> {
  UserRole _role = UserRole.donor;
  bool _acceptedTerms = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);
    final border = AppColors.borderOf(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: border,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Continue with Google',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: heading,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Choose your role before signing in with your Gmail account. Existing accounts keep their saved role.',
              style: TextStyle(fontSize: 13.5, color: muted),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _MiniRoleTile(
                    icon: Icons.favorite_rounded,
                    label: 'Donor',
                    selected: _role == UserRole.donor,
                    onTap: () => setState(() => _role = UserRole.donor),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MiniRoleTile(
                    icon: Icons.storefront_rounded,
                    label: 'Organization',
                    selected: _role == UserRole.organization,
                    onTap: () => setState(() => _role = UserRole.organization),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Checkbox(
                  value: _acceptedTerms,
                  activeColor: AppColors.primary,
                  onChanged: (v) {
                    setState(() {
                      _acceptedTerms = v ?? false;
                      if (_acceptedTerms) _error = null;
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
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.danger,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 16),
            GradientButton(
              label: 'Continue as ${_role == UserRole.donor ? 'Donor' : 'Organization'}',
              trailingIcon: Icons.arrow_forward_rounded,
              onPressed: () {
                if (!_acceptedTerms) {
                  setState(() {
                    _error = 'Please agree to the Terms & Conditions first.';
                  });
                  return;
                }
                Navigator.of(context).pop(_role);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniRoleTile extends StatelessWidget {
  const _MiniRoleTile({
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          gradient: selected ? AppColors.softSurfaceGradientOf(context) : null,
          color: selected ? null : AppColors.backgroundOf(context),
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
              color:
                  selected ? AppColors.primary : AppColors.textPrimaryOf(context),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: selected
                    ? AppColors.primary
                    : AppColors.textPrimaryOf(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog({required this.initialEmail});

  final String initialEmail;

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  final _emailFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  late final TextEditingController _emailController;
  final _codeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _codeSent = false;
  bool _submitting = false;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  OtpSendResult? _otpResult;
  String? _errorText;
  String? _infoText;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _emailController.dispose();
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _sendCode({bool isResend = false}) async {
    if (!_codeSent && !(_emailFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _errorText = null;
      _infoText = null;
    });
    final auth = context.read<AuthProvider>();
    final res = await auth.sendPasswordResetCode(
      email: _emailController.text.trim(),
    );
    if (!mounted) return;
    if (res != null) {
      setState(() {
        _otpResult = res;
        _codeSent = true;
        _submitting = false;
        _errorText = null;
        _infoText = isResend ? 'A fresh 6-digit code has been sent.' : null;
      });
    } else {
      setState(() {
        _submitting = false;
        _errorText = auth.errorMessage ?? 'Could not send reset code.';
      });
    }
  }

  Future<void> _submitReset() async {
    if (!(_resetFormKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    final auth = context.read<AuthProvider>();
    final msg = await auth.resetPasswordWithCode(
      email: _emailController.text.trim(),
      code: _codeController.text.trim(),
      newPassword: _newPasswordController.text,
      confirmPassword: _confirmPasswordController.text,
    );
    if (!mounted) return;
    if (msg != null) {
      Navigator.of(context).pop(_emailController.text.trim());
    } else {
      setState(() {
        _submitting = false;
        _errorText = auth.errorMessage ?? 'Could not reset password.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        _codeSent ? 'Enter code & new password' : 'Reset your password',
        style: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w800,
          color: heading,
        ),
      ),
      content: SingleChildScrollView(
        child: !_codeSent
            ? Form(
                key: _emailFormKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Enter your registered GivePoint email address and we will send you a 6-digit verification code.',
                      style: TextStyle(fontSize: 13, color: muted, height: 1.4),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email address',
                        hintText: 'maria.santos@email.com',
                        prefixIcon: Icon(Icons.email_outlined, size: 18),
                      ),
                      validator: Validators.email,
                    ),
                    if (_errorText != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _errorText!,
                        style: const TextStyle(
                          color: AppColors.danger,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              )
            : Form(
                key: _resetFormKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _otpResult?.isPreview == true
                          ? 'Verification code for ${_emailController.text.trim()}:'
                          : 'Enter the 6-digit code sent to ${_emailController.text.trim()} and choose a new password.',
                      style: TextStyle(fontSize: 12.5, color: muted, height: 1.4),
                    ),
                    if (_otpResult?.isPreview == true) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.mintSurfaceOf(context),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          children: [
                            Text(
                              _otpResult!.previewCode!,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 6,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Preview code (email provider not yet connected)',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _codeController,
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      decoration: const InputDecoration(
                        labelText: '6-digit verification code',
                        hintText: '123456',
                        counterText: '',
                      ),
                      validator: (v) {
                        final t = (v ?? '').trim();
                        if (t.length != 6 || int.tryParse(t) == null) {
                          return 'Enter the 6-digit code.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _newPasswordController,
                      obscureText: _obscureNew,
                      decoration: InputDecoration(
                        labelText: 'New password',
                        hintText: 'At least 8 characters',
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureNew
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 18,
                          ),
                          onPressed: () =>
                              setState(() => _obscureNew = !_obscureNew),
                        ),
                      ),
                      validator: Validators.password,
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _confirmPasswordController,
                      obscureText: _obscureConfirm,
                      decoration: InputDecoration(
                        labelText: 'Confirm new password',
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureConfirm
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 18,
                          ),
                          onPressed: () => setState(
                            () => _obscureConfirm = !_obscureConfirm,
                          ),
                        ),
                      ),
                      validator: (v) => Validators.confirmPassword(
                        v,
                        _newPasswordController.text,
                      ),
                    ),
                    if (_infoText != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _infoText!,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                    if (_errorText != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _errorText!,
                        style: const TextStyle(
                          color: AppColors.danger,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        if (_codeSent)
          TextButton(
            onPressed: _submitting ? null : () => _sendCode(isResend: true),
            child: const Text('Resend code'),
          ),
        FilledButton(
          onPressed: _submitting
              ? null
              : (_codeSent ? _submitReset : () => _sendCode()),
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(_codeSent ? 'Save password' : 'Send code'),
        ),
      ],
    );
  }
}
