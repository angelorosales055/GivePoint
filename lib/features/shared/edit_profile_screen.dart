import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/gradient_button.dart';
import '../../widgets/user_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _profileFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  Uint8List? _pickedAvatarBytes;
  String? _pickedAvatarName;
  bool _useGoogleAvatar = false;
  bool _removeAvatar = false;
  String? _avatarError;

  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    _nameController = TextEditingController(text: user?.name ?? '');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AuthProvider>().clearError();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 3 * 1024 * 1024) {
        if (!mounted) return;
        setState(() {
          _avatarError = 'Profile picture must be 3 MB or smaller.';
        });
        return;
      }
      if (!mounted) return;
      setState(() {
        _pickedAvatarBytes = bytes;
        _pickedAvatarName = file.name;
        _useGoogleAvatar = false;
        _removeAvatar = false;
        _avatarError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _avatarError = 'Unable to read the selected image. Choose a JPG, PNG, or WEBP.';
      });
    }
  }

  Future<void> _saveProfile() async {
    final auth = context.read<AuthProvider>();
    auth.clearError();
    if (!(_profileFormKey.currentState?.validate() ?? false)) return;

    final ok = await auth.updateProfile(
      name: _nameController.text.trim(),
      avatarBytes: _pickedAvatarBytes,
      avatarFileName: _pickedAvatarName,
      useGoogleAvatar: _useGoogleAvatar,
      removeAvatar: _removeAvatar,
    );
    if (!mounted) return;
    if (ok) {
      setState(() {
        _pickedAvatarBytes = null;
        _pickedAvatarName = null;
        _useGoogleAvatar = false;
        _removeAvatar = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Profile updated successfully.')),
        );
    } else if (auth.errorMessage != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(auth.errorMessage!)));
    }
  }

  Future<void> _updatePassword() async {
    final auth = context.read<AuthProvider>();
    auth.clearError();
    if (!(_passwordFormKey.currentState?.validate() ?? false)) return;

    final msg = await auth.changePassword(
      currentPassword: _currentPasswordController.text,
      newPassword: _newPasswordController.text,
      confirmPassword: _confirmPasswordController.text,
    );
    if (!mounted) return;
    if (msg != null) {
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    } else if (auth.errorMessage != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(auth.errorMessage!)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    if (user == null) return const SizedBox.shrink();

    final bg = AppColors.backgroundOf(context);
    final card = AppColors.cardOf(context);
    final border = AppColors.borderOf(context);
    final heading = AppColors.headingOf(context);
    final muted = AppColors.textMutedOf(context);

    final effectiveAvatarUrl = _removeAvatar ? null : user.avatarUrl;

    return Scaffold(
      backgroundColor: bg,
      appBar: AppBar(
        backgroundColor: card,
        title: const Text('Edit profile & password'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Profile photo + name card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Form(
                  key: _profileFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Column(
                          children: [
                            UserAvatar(
                              name: _nameController.text.isNotEmpty
                                  ? _nameController.text
                                  : user.name,
                              avatarUrl: effectiveAvatarUrl,
                              localBytes: _pickedAvatarBytes,
                              radius: 44,
                              backgroundColor: AppColors.primary,
                              showEditBadge: true,
                              onTap: _pickAvatar,
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              alignment: WrapAlignment.center,
                              children: [
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 38),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                  ),
                                  onPressed: auth.isLoading ? null : _pickAvatar,
                                  icon: const Icon(
                                    Icons.photo_library_outlined,
                                    size: 16,
                                  ),
                                  label: const Text('Change photo'),
                                ),
                                if (user.hasGoogleAvatar)
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 38),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                    ),
                                    onPressed: auth.isLoading
                                        ? null
                                        : () {
                                            setState(() {
                                              _pickedAvatarBytes = null;
                                              _pickedAvatarName = null;
                                              _useGoogleAvatar = true;
                                              _removeAvatar = false;
                                              _avatarError = null;
                                            });
                                          },
                                    icon: const Icon(
                                      Icons.account_circle_outlined,
                                      size: 16,
                                    ),
                                    label: const Text('Use Gmail photo'),
                                  ),
                                if (effectiveAvatarUrl != null ||
                                    _pickedAvatarBytes != null)
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppColors.danger,
                                    ),
                                    onPressed: auth.isLoading
                                        ? null
                                        : () {
                                            setState(() {
                                              _pickedAvatarBytes = null;
                                              _pickedAvatarName = null;
                                              _useGoogleAvatar = false;
                                              _removeAvatar = true;
                                              _avatarError = null;
                                            });
                                          },
                                    child: const Text('Remove'),
                                  ),
                              ],
                            ),
                            if (_useGoogleAvatar) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Will restore your Gmail profile picture when saved.',
                                style: TextStyle(fontSize: 12, color: muted),
                              ),
                            ],
                            if (_avatarError != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                _avatarError!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.danger,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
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
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Your display name',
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
                        initialValue: user.email,
                        readOnly: true,
                        decoration: const InputDecoration(
                          suffixIcon: Icon(Icons.lock_outline_rounded, size: 18),
                        ),
                      ),
                      const SizedBox(height: 18),
                      GradientButton(
                        label: 'Save profile',
                        icon: Icons.check_rounded,
                        isLoading: auth.isLoading,
                        onPressed: _saveProfile,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Change password card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: card,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Form(
                  key: _passwordFormKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.password_rounded,
                            color: AppColors.primary,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            user.isGoogleOnly
                                ? 'Set a password'
                                : 'Change password',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: heading,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user.isGoogleOnly
                            ? 'Add a GivePoint password so you can also sign in with email and password. Stored securely hashed.'
                            : 'Enter your current password and choose a new password (at least 8 characters).',
                        style: TextStyle(fontSize: 13, color: muted),
                      ),
                      const SizedBox(height: 16),
                      if (!user.isGoogleOnly) ...[
                        Text(
                          'Current password',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: heading,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _currentPasswordController,
                          obscureText: _obscureCurrent,
                          decoration: InputDecoration(
                            hintText: 'Enter current password',
                            errorText: auth.fieldError('current_password'),
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscureCurrent
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                color: muted,
                              ),
                              onPressed: () => setState(
                                () => _obscureCurrent = !_obscureCurrent,
                              ),
                            ),
                          ),
                          validator: (v) => Validators.requiredField(
                            v,
                            label: 'Current password',
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      Text(
                        'New password',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: heading,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _newPasswordController,
                        obscureText: _obscureNew,
                        decoration: InputDecoration(
                          hintText: 'At least 8 characters',
                          errorText: auth.fieldError('new_password'),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureNew
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: muted,
                            ),
                            onPressed: () =>
                                setState(() => _obscureNew = !_obscureNew),
                          ),
                        ),
                        validator: Validators.password,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Confirm new password',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: heading,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextFormField(
                        controller: _confirmPasswordController,
                        obscureText: _obscureConfirm,
                        decoration: InputDecoration(
                          hintText: 'Re-enter new password',
                          errorText:
                              auth.fieldError('new_password_confirmation'),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscureConfirm
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: muted,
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
                      const SizedBox(height: 18),
                      OutlinedButton.icon(
                        onPressed: auth.isLoading ? null : _updatePassword,
                        icon: const Icon(Icons.lock_reset_rounded, size: 18),
                        label: Text(
                          user.isGoogleOnly
                              ? 'Set password'
                              : 'Update password',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
