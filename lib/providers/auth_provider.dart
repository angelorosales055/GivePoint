import 'package:flutter/foundation.dart';
import '../core/network/api_client.dart';
import '../models/item_category.dart';
import '../models/user.dart';
import '../services/auth_service.dart';

class PendingGoogleSignIn {
  const PendingGoogleSignIn({
    required this.accessToken,
    required this.email,
    required this.name,
    this.refreshToken,
  });

  final String accessToken;
  final String email;
  final String name;
  final String? refreshToken;
}

class AuthProvider extends ChangeNotifier {
  AuthProvider({required this._authService, this.initialUri});

  final AuthService _authService;
  final Uri? initialUri;
  String? _lastHandledOAuthToken;

  UserModel? _user;
  List<ItemCategory> _categories = const [];
  PendingGoogleSignIn? _pendingGoogleSignIn;
  bool _isInitializing = true;
  bool _isLoading = false;
  String? _errorMessage;
  Map<String, List<String>> _fieldErrors = const {};

  UserModel? get user => _user;
  List<ItemCategory> get categories => _categories;
  PendingGoogleSignIn? get pendingGoogleSignIn => _pendingGoogleSignIn;
  bool get isInitializing => _isInitializing;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _user != null;
  UserRole? get role => _user?.role;
  String? get errorMessage => _errorMessage;
  Map<String, List<String>> get fieldErrors => _fieldErrors;

  String? fieldError(String field) {
    final errors = _fieldErrors[field];
    return (errors != null && errors.isNotEmpty) ? errors.first : null;
  }

  void clearError() {
    if (_errorMessage != null || _fieldErrors.isNotEmpty) {
      _errorMessage = null;
      _fieldErrors = const {};
      notifyListeners();
    }
  }

  Future<void> initialize() async {
    _isInitializing = true;
    notifyListeners();

    try {
      // Check if returning from Supabase Google OAuth redirect (Web or initial deep link).
      final startupUri = initialUri ?? (kIsWeb ? Uri.base : null);
      if (startupUri != null && _hasOAuthPayload(startupUri)) {
        await _processOAuthUriInternal(startupUri);
      } else {
        _user = await _authService.restoreSession();
        if (_user != null) {
          await loadCategories();
        }
      }
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  static bool hasOAuthPayload(Uri uri) => _hasOAuthPayload(uri);

  static bool _hasOAuthPayload(Uri uri) {
    final frag = uri.fragment;
    return frag.contains('access_token=') ||
        frag.contains('error_description=') ||
        uri.queryParameters.containsKey('access_token') ||
        uri.queryParameters.containsKey('error_description');
  }

  static Map<String, String> _parseOAuthParams(Uri uri) {
    final combined = <String, String>{...uri.queryParameters};
    final fragment = uri.fragment;
    if (fragment.isNotEmpty && fragment.contains('=')) {
      var clean = fragment;
      final qIdx = clean.indexOf('?');
      if (qIdx >= 0) {
        clean = clean.substring(qIdx + 1);
      } else if (clean.startsWith('/')) {
        clean = clean.substring(1);
      }
      try {
        combined.addAll(Uri.splitQueryString(clean));
      } catch (_) {
        // Ignore non-query fragments such as normal GoRouter hash paths.
      }
    }
    return combined;
  }

  Future<bool> handleGoogleOAuthUri(Uri uri) async {
    final params = _parseOAuthParams(uri);
    final token = params['access_token'];
    if (token != null && token == _lastHandledOAuthToken) {
      return _user != null;
    }
    _isLoading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      return await _processOAuthUriInternal(uri);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> _processOAuthUriInternal(Uri uri) async {
    final params = _parseOAuthParams(uri);
    final oauthError = params['error_description'] ?? params['error'];
    final accessToken = params['access_token'];
    final refreshToken = params['refresh_token'];

    if (oauthError != null &&
        oauthError.isNotEmpty &&
        (accessToken == null || accessToken.isEmpty)) {
      _errorMessage = Uri.decodeComponent(oauthError.replaceAll('+', ' '));
      return false;
    }

    if (accessToken == null || accessToken.isEmpty) {
      return false;
    }
    if (accessToken == _lastHandledOAuthToken) {
      return _user != null;
    }
    _lastHandledOAuthToken = accessToken;

    final rawRole = params['preferred_role']?.toLowerCase();
    final preferredRole = rawRole == 'donor'
        ? UserRole.donor
        : (rawRole == 'organization' ? UserRole.organization : null);

    return _verifyGoogleTokenInternal(
      accessToken,
      refreshToken: refreshToken,
      preferredRole: preferredRole,
    );
  }

  Future<void> loadCategories() async {
    try {
      _categories = await _authService.fetchItemCategories();
      notifyListeners();
    } catch (_) {
      // Categories will be retried when relevant screens open.
    }
  }

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final result = await _authService.login(email: email, password: password);
      _user = result.user;
      await loadCategories();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      return false;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<OtpSendResult?> sendSignUpOtp({
    required String name,
    required String email,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      return await _authService.sendSignUpOtp(name: name, email: email);
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      return null;
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<OtpSendResult?> sendPasswordResetCode({
    required String email,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      return await _authService.sendPasswordResetCode(email: email);
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      return null;
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<String?> resetPasswordWithCode({
    required String email,
    required String code,
    required String newPassword,
    required String confirmPassword,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      return await _authService.resetPasswordWithCode(
        email: email,
        code: code,
        newPassword: newPassword,
        confirmPassword: confirmPassword,
      );
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      return null;
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void applyUpdatedUser(UserModel updated) {
    _user = updated;
    notifyListeners();
  }

  Future<void> refreshProfileSilently() async {
    try {
      final restored = await _authService.restoreSession();
      if (restored != null) {
        _user = restored;
        notifyListeners();
      }
    } catch (_) {
      // Non-blocking refresh.
    }
  }

  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    required UserRole role,
    String? otpCode,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final result = await _authService.register(
        name: name,
        email: email,
        password: password,
        passwordConfirmation: passwordConfirmation,
        role: role,
        otpCode: otpCode,
      );
      _user = result.user;
      await loadCategories();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      return false;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> startGoogleSignIn({UserRole? preferredRole}) async {
    _isLoading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final launched = await _authService.launchGoogleOAuth(
        preferredRole: preferredRole,
      );
      if (!launched) {
        _errorMessage =
            'Could not open Google sign-in. Make sure Google OAuth is enabled in Supabase.';
      }
      return launched;
    } catch (e) {
      _errorMessage = 'Could not launch Google sign-in: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> handleGoogleAccessToken(
    String accessToken, {
    UserRole? preferredRole,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      return await _verifyGoogleTokenInternal(
        accessToken,
        preferredRole: preferredRole,
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> _verifyGoogleTokenInternal(
    String accessToken, {
    String? refreshToken,
    UserRole? preferredRole,
  }) async {
    try {
      final res = await _authService.verifyGoogleAccessToken(
        accessToken: accessToken,
        refreshToken: refreshToken,
        preferredRole: preferredRole,
      );
      if (res.needsRole) {
        _pendingGoogleSignIn = PendingGoogleSignIn(
          accessToken: res.accessToken,
          refreshToken: refreshToken,
          email: res.email ?? '',
          name: res.name ?? 'GivePoint User',
        );
        return false;
      }
      _pendingGoogleSignIn = null;
      _user = res.user;
      await loadCategories();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    }
  }

  Future<bool> completeGoogleRole({required UserRole role}) async {
    final pending = _pendingGoogleSignIn;
    if (pending == null) return false;

    _isLoading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final result = await _authService.completeGoogleRole(
        accessToken: pending.accessToken,
        refreshToken: pending.refreshToken,
        role: role,
        name: pending.name,
      );
      _pendingGoogleSignIn = null;
      _user = result.user;
      await loadCategories();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return false;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void cancelPendingGoogleSignIn() {
    _pendingGoogleSignIn = null;
    _errorMessage = null;
    notifyListeners();
  }

  Future<bool> updateProfile({
    required String name,
    Uint8List? avatarBytes,
    String? avatarFileName,
    bool useGoogleAvatar = false,
    bool removeAvatar = false,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      _user = await _authService.updateProfile(
        name: name,
        avatarBytes: avatarBytes,
        avatarFileName: avatarFileName,
        useGoogleAvatar: useGoogleAvatar,
        removeAvatar: removeAvatar,
      );
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      return false;
    } catch (e) {
      _errorMessage = e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<String?> changePassword({
    String? currentPassword,
    required String newPassword,
    required String confirmPassword,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    try {
      final msg = await _authService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
        confirmPassword: confirmPassword,
      );
      return msg;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      return null;
    } catch (e) {
      _errorMessage = e.toString();
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signOut() async {
    await _authService.logout();
    _user = null;
    _pendingGoogleSignIn = null;
    _categories = const [];
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();
  }

  Future<void> handleSessionExpired() async {
    if (_user == null) return;
    await _authService.clearLocalSession();
    _user = null;
    _pendingGoogleSignIn = null;
    _categories = const [];
    notifyListeners();
  }
}
