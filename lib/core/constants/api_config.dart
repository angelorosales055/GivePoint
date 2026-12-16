class ApiConfig {
  ApiConfig._();

  static const String _envSupabaseUrl =
      String.fromEnvironment('SUPABASE_URL');
  static const String _envBaseUrl =
      String.fromEnvironment('API_BASE_URL');
  static const String _envSupabaseKey =
      String.fromEnvironment('SUPABASE_ANON_KEY');

  /// Configured at build/run time via `--dart-define-from-file=dart_defines.json`
  /// (see `dart_defines.example.json`). Never commit real keys to source control.
  static String get supabaseProjectUrl => _envSupabaseUrl;

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) {
      return _envBaseUrl;
    }
    if (_envSupabaseUrl.isNotEmpty) {
      return '$_envSupabaseUrl/functions/v1/api';
    }
    return 'http://127.0.0.1:8000/api';
  }

  static String get supabasePublishableKey => _envSupabaseKey;

  static bool get isSupabaseBackend =>
      baseUrl.contains('.supabase.co') && supabasePublishableKey.isNotEmpty;

  static Uri googleOAuthUri({required String redirectTo}) {
    return Uri.parse('$supabaseProjectUrl/auth/v1/authorize').replace(
      queryParameters: {
        'provider': 'google',
        'redirect_to': redirectTo,
        'prompt': 'select_account',
      },
    );
  }
}
