import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/constants/api_config.dart';
import '../core/network/api_client.dart';
import '../core/network/token_storage.dart';
import '../models/item_category.dart';
import '../models/user.dart';

class AuthResult {
  const AuthResult({
    required this.token,
    required this.user,
  });

  final String token;
  final UserModel user;
}

class GoogleAuthResponse {
  const GoogleAuthResponse({
    required this.needsRole,
    required this.accessToken,
    this.user,
    this.email,
    this.name,
  });

  final bool needsRole;
  final String accessToken;
  final UserModel? user;
  final String? email;
  final String? name;
}

class OtpSendResult {
  const OtpSendResult({
    required this.sent,
    required this.delivery,
    required this.message,
    this.previewCode,
    this.expiresInSeconds = 600,
  });

  final bool sent;
  final String delivery; // 'email' | 'preview'
  final String message;
  final String? previewCode;
  final int expiresInSeconds;

  bool get isPreview => delivery == 'preview' && previewCode != null;
}

class AuthService {
  AuthService({
    required this._apiClient,
    required this._tokenStorage,
  });

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;

  Future<OtpSendResult> sendSignUpOtp({
    required String name,
    required String email,
  }) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/auth/send-otp',
      data: {
        'name': name.trim(),
        'email': email.trim(),
      },
    );
    final data = response.data ?? const <String, dynamic>{};
    return OtpSendResult(
      sent: data['sent'] as bool? ?? true,
      delivery: data['delivery'] as String? ?? 'email',
      message: data['message'] as String? ?? 'Verification code sent.',
      previewCode: data['preview_code'] as String?,
      expiresInSeconds: (data['expires_in_seconds'] as num?)?.toInt() ?? 600,
    );
  }

  Future<OtpSendResult> sendPasswordResetCode({
    required String email,
  }) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/auth/forgot-password',
      data: {'email': email.trim()},
    );
    final data = response.data ?? const <String, dynamic>{};
    return OtpSendResult(
      sent: data['sent'] as bool? ?? true,
      delivery: data['delivery'] as String? ?? 'email',
      message: data['message'] as String? ?? 'Reset code sent.',
      previewCode: data['preview_code'] as String?,
      expiresInSeconds: (data['expires_in_seconds'] as num?)?.toInt() ?? 600,
    );
  }

  Future<String> resetPasswordWithCode({
    required String email,
    required String code,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/auth/reset-password',
      data: {
        'email': email.trim(),
        'code': code.trim(),
        'new_password': newPassword,
        'new_password_confirmation': confirmPassword,
      },
    );
    return response.data?['message'] as String? ??
        'Password updated! You can now sign in with your new password.';
  }

  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    required UserRole role,
    String? otpCode,
  }) async {
    assert(role != UserRole.admin, 'Admin role cannot be chosen at sign-up.');
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/register',
      data: {
        'name': name.trim(),
        'email': email.trim(),
        'password': password,
        'password_confirmation': passwordConfirmation,
        'role': role.value,
        if (otpCode != null && otpCode.trim().isNotEmpty)
          'otp_code': otpCode.trim(),
      },
    );
    final data = response.data!;
    final token = data['token'] as String;
    final refreshToken = data['refresh_token'] as String?;
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    await _tokenStorage.writeToken(token);
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _tokenStorage.writeRefreshToken(refreshToken);
    }
    return AuthResult(token: token, user: user);
  }

  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/login',
      data: {
        'email': email.trim(),
        'password': password,
      },
    );
    final data = response.data!;
    final token = data['token'] as String;
    final refreshToken = data['refresh_token'] as String?;
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    await _tokenStorage.writeToken(token);
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _tokenStorage.writeRefreshToken(refreshToken);
    }
    return AuthResult(token: token, user: user);
  }

  Future<bool> launchGoogleOAuth({UserRole? preferredRole}) async {
    final baseRedirect = kIsWeb
        ? '${Uri.base.origin}/'
        : 'givepoint://login-callback';
    final redirectTo = (preferredRole != null && preferredRole != UserRole.admin)
        ? '$baseRedirect?preferred_role=${preferredRole.value}'
        : baseRedirect;
    final uri = ApiConfig.googleOAuthUri(redirectTo: redirectTo);
    return launchUrl(
      uri,
      mode: kIsWeb
          ? LaunchMode.platformDefault
          : LaunchMode.externalApplication,
      webOnlyWindowName: kIsWeb ? '_self' : null,
    );
  }

  Future<GoogleAuthResponse> verifyGoogleAccessToken({
    required String accessToken,
    String? refreshToken,
    UserRole? preferredRole,
  }) async {
    final payload = <String, dynamic>{
      'access_token': accessToken,
      if (preferredRole != null && preferredRole != UserRole.admin)
        'role': preferredRole.value,
    };
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/auth/google',
      data: payload,
    );
    final data = response.data!;
    final needsRole = data['needs_role'] as bool? ?? false;
    if (needsRole) {
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _tokenStorage.writeRefreshToken(refreshToken);
      }
      return GoogleAuthResponse(
        needsRole: true,
        accessToken: accessToken,
        email: data['email'] as String?,
        name: data['name'] as String?,
      );
    }
    final token = data['token'] as String? ?? accessToken;
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    await _tokenStorage.writeToken(token);
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _tokenStorage.writeRefreshToken(refreshToken);
    }
    return GoogleAuthResponse(
      needsRole: false,
      accessToken: token,
      user: user,
    );
  }

  Future<AuthResult> completeGoogleRole({
    required String accessToken,
    String? refreshToken,
    required UserRole role,
    String? name,
  }) async {
    assert(role != UserRole.admin, 'Admin role cannot be chosen at sign-up.');
    final response = await _apiClient.post<Map<String, dynamic>>(
      '/auth/google/complete',
      data: {
        'access_token': accessToken,
        'role': role.value,
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      },
    );
    final data = response.data!;
    final token = data['token'] as String? ?? accessToken;
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    await _tokenStorage.writeToken(token);
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _tokenStorage.writeRefreshToken(refreshToken);
    }
    return AuthResult(token: token, user: user);
  }

  Future<String?> refreshAccessToken() async {
    final refreshToken = await _tokenStorage.readRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      return null;
    }
    try {
      final response = await _apiClient.post<Map<String, dynamic>>(
        '/refresh',
        data: {'refresh_token': refreshToken},
      );
      final data = response.data;
      final newToken = data?['token'] as String?;
      final newRefresh = data?['refresh_token'] as String?;
      if (newToken == null || newToken.isEmpty) {
        return null;
      }
      await _tokenStorage.writeToken(newToken);
      if (newRefresh != null && newRefresh.isNotEmpty) {
        await _tokenStorage.writeRefreshToken(newRefresh);
      }
      return newToken;
    } catch (_) {
      return null;
    }
  }

  Future<UserModel?> restoreSession() async {
    final token = await _tokenStorage.readToken();
    if (token == null || token.isEmpty) {
      return null;
    }
    try {
      final response = await _apiClient.get<Map<String, dynamic>>('/me');
      final data = response.data;
      if (data == null || data['user'] == null) {
        return null;
      }
      return UserModel.fromJson(data['user'] as Map<String, dynamic>);
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        final refreshed = await refreshAccessToken();
        if (refreshed != null) {
          try {
            final retry = await _apiClient.get<Map<String, dynamic>>('/me');
            final userJson = retry.data?['user'] as Map<String, dynamic>?;
            if (userJson != null) {
              return UserModel.fromJson(userJson);
            }
          } catch (_) {
            // Fall through to clearing invalid session.
          }
        }
        await _tokenStorage.deleteToken();
        return null;
      }
      if (e.statusCode == 403) {
        await _tokenStorage.deleteToken();
        return null;
      }
      rethrow;
    }
  }

  Future<void> logout() async {
    try {
      await _apiClient.post<void>('/logout');
    } catch (_) {
      // Clear local token even if server revoke fails offline.
    } finally {
      await _tokenStorage.deleteToken();
    }
  }

  Future<void> clearLocalSession() => _tokenStorage.deleteToken();

  Future<List<ItemCategory>> fetchItemCategories() async {
    final response =
        await _apiClient.get<Map<String, dynamic>>('/item-categories');
    final items = response.data?['data'] as List<dynamic>? ?? const [];
    return items
        .whereType<Map<String, dynamic>>()
        .map(ItemCategory.fromJson)
        .toList();
  }

  Future<UserModel> updateProfile({
    required String name,
    Uint8List? avatarBytes,
    String? avatarFileName,
    bool useGoogleAvatar = false,
    bool removeAvatar = false,
  }) async {
    if (avatarBytes != null && avatarFileName != null) {
      final formData = FormData.fromMap({
        'name': name.trim(),
        'avatar': MultipartFile.fromBytes(
          avatarBytes,
          filename: avatarFileName,
        ),
      });
      final response = await _apiClient.post<Map<String, dynamic>>(
        '/me/profile',
        data: formData,
      );
      return UserModel.fromJson(
        response.data!['user'] as Map<String, dynamic>,
      );
    }

    final response = await _apiClient.put<Map<String, dynamic>>(
      '/me/profile',
      data: {
        'name': name.trim(),
        if (useGoogleAvatar) 'use_google_avatar': true,
        if (removeAvatar) 'remove_avatar': true,
      },
    );
    return UserModel.fromJson(
      response.data!['user'] as Map<String, dynamic>,
    );
  }

  Future<String> changePassword({
    String? currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    final response = await _apiClient.put<Map<String, dynamic>>(
      '/me/password',
      data: {
        if (currentPassword != null && currentPassword.isNotEmpty)
          'current_password': currentPassword,
        'new_password': newPassword,
        'new_password_confirmation': confirmPassword,
      },
    );
    return response.data?['message'] as String? ??
        'Password updated successfully.';
  }
}
