import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:givepoint/core/constants/app_messages.dart';
import 'package:givepoint/core/network/api_client.dart';
import 'package:givepoint/core/network/token_storage.dart';
import 'package:givepoint/core/router/app_router.dart';
import 'package:givepoint/core/theme/app_theme.dart';
import 'package:givepoint/core/utils/validators.dart';
import 'package:givepoint/models/item_category.dart';
import 'package:givepoint/models/user.dart';
import 'package:givepoint/providers/auth_provider.dart';
import 'package:givepoint/providers/centers_provider.dart';
import 'package:givepoint/providers/saved_centers_provider.dart';
import 'package:givepoint/services/auth_service.dart';
import 'package:givepoint/services/centers_service.dart';
import 'package:givepoint/services/location_service.dart';
import 'package:givepoint/services/saved_centers_service.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

class FakeAuthService extends AuthService {
  FakeAuthService({
    this.nextUser,
    this.nextError,
  }) : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
          tokenStorage: InMemoryTokenStorage(),
        );

  UserModel? nextUser;
  ApiException? nextError;

  @override
  Future<UserModel?> restoreSession() async => null;

  @override
  Future<List<ItemCategory>> fetchItemCategories() async => const [
        ItemCategory(id: 1, name: 'Clothes'),
        ItemCategory(id: 2, name: 'Food'),
      ];

  @override
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    if (nextError != null) throw nextError!;
    return AuthResult(token: 'fake-token', user: nextUser!);
  }

  @override
  Future<OtpSendResult> sendSignUpOtp({
    required String name,
    required String email,
  }) async {
    if (nextError != null) throw nextError!;
    return const OtpSendResult(
      sent: true,
      delivery: 'preview',
      message: 'Preview code sent.',
      previewCode: '123456',
    );
  }

  @override
  Future<AuthResult> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    required UserRole role,
    String? otpCode,
  }) async {
    if (nextError != null) throw nextError!;
    return AuthResult(
      token: 'fake-token',
      user: UserModel(
        id: 99,
        name: name,
        email: email,
        role: role,
        status: 'active',
      ),
    );
  }
}

class _StubCentersService extends CentersService {
  _StubCentersService()
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
        );

  @override
  Future<CentersPageResult> fetchNearbyCenters({
    required double lat,
    required double lng,
    required double radiusKm,
    String? query,
    List<int> categoryIds = const [],
    int page = 1,
    int perPage = 20,
  }) async {
    return CentersPageResult(
      centers: const [],
      total: 0,
      currentPage: 1,
      lastPage: 1,
      radiusKm: radiusKm,
    );
  }
}

class _StubLocationService extends LocationService {
  @override
  Future<DetectedLocation> detectCurrentLocation() async {
    return const DetectedLocation(
      coordinates: LatLng(14.6507, 121.0494),
      label: 'Quezon City',
      fromGps: true,
    );
  }
}

void main() {
  group('Validators', () {
    test('accepts Philippine mobile and landline numbers', () {
      expect(Validators.phPhone('0917 555 0142'), isNull);
      expect(Validators.phPhone('+639175550142'), isNull);
      expect(Validators.phPhone('(02) 8555 0120'), isNull);
      expect(Validators.phPhone('12345'), isNotNull);
    });

    test('validates operating hours closing time later than opening time', () {
      expect(
        Validators.operatingHoursRange(
          const TimeOfDay(hour: 9, minute: 0),
          const TimeOfDay(hour: 17, minute: 0),
        ),
        isNull,
      );
      expect(
        Validators.operatingHoursRange(
          const TimeOfDay(hour: 17, minute: 0),
          const TimeOfDay(hour: 9, minute: 0),
        ),
        AppMessages.invalidOperatingHours,
      );
    });
  });

  testWidgets('Sign up only allows Donor or Organization, never Admin',
      (tester) async {
    final service = FakeAuthService();
    final provider = AuthProvider(authService: service);
    await provider.initialize();
    final router = AppRouter(provider).router;

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: provider,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create an account'));
    await tester.pumpAndSettle();

    expect(find.text('Donor'), findsOneWidget);
    expect(find.text('Organization'), findsOneWidget);
    expect(find.text('Admin'), findsNothing);
  });

  testWidgets('Role-based routing lands donor on Donor home after sign-in',
      (tester) async {
    final service = FakeAuthService(
      nextUser: const UserModel(
        id: 2,
        name: 'Maria Santos',
        email: 'maria.santos@email.com',
        role: UserRole.donor,
        status: 'active',
      ),
    );
    final provider = AuthProvider(authService: service);
    await provider.initialize();
    final centersProvider = CentersProvider(
      centersService: _StubCentersService(),
      locationService: _StubLocationService(),
    );
    final savedProvider = SavedCentersProvider(
      service: SavedCentersService(
        apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
      ),
    );
    final router = AppRouter(provider).router;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: provider),
          ChangeNotifierProvider<CentersProvider>.value(value: centersProvider),
          ChangeNotifierProvider<SavedCentersProvider>.value(
            value: savedProvider,
          ),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('I already have an account'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'maria.santos@email.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'Password123!');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Nearby centers'), findsOneWidget);
    expect(find.text('Explore'), findsOneWidget);

    // Role guard prevents Donor from navigating directly to /admin or /org
    router.go('/admin');
    await tester.pumpAndSettle();
    expect(find.text('Nearby centers'), findsOneWidget);

    router.go('/org');
    await tester.pumpAndSettle();
    expect(find.text('Nearby centers'), findsOneWidget);
  });

  testWidgets('Sign in & Sign up validate fields and display exact server errors',
      (tester) async {
    final service = FakeAuthService(
      nextError: ApiException(
        message: AppMessages.invalidCredentials,
        statusCode: 401,
      ),
    );
    final provider = AuthProvider(authService: service);
    await provider.initialize();
    final router = AppRouter(provider).router;

    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: provider,
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    // Sign in validation: empty submit shows inline errors
    await tester.tap(find.text('I already have an account'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
    await tester.pump();
    expect(find.text('Email address is required.'), findsOneWidget);
    expect(find.text('Password is required.'), findsOneWidget);

    // Invalid credentials displays exact Section 10 message
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'maria.santos@email.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'wrongpass');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
    await tester.pumpAndSettle();
    expect(find.text(AppMessages.invalidCredentials), findsOneWidget);

    // Switch to Sign up and check password + duplicate email validation
    final createLink = find.textContaining('Create an account');
    await tester.ensureVisible(createLink);
    await tester.tap(createLink);
    await tester.pumpAndSettle();

    service.nextError = ApiException(
      message: AppMessages.duplicateEmail,
      statusCode: 422,
      fieldErrors: {
        'email': [AppMessages.duplicateEmail],
      },
    );

    await tester.enterText(find.byType(TextFormField).at(0), 'Maria Santos');
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'maria.santos@email.com',
    );
    await tester.enterText(find.byType(TextFormField).at(2), 'short');
    await tester.enterText(find.byType(TextFormField).at(3), 'mismatch');
    final createBtn = find.widgetWithText(ElevatedButton, 'Create account');
    await tester.ensureVisible(createBtn);
    await tester.tap(createBtn);
    await tester.pump();
    expect(find.text('Password must be at least 8 characters.'), findsOneWidget);
    expect(find.text('Passwords do not match.'), findsOneWidget);
    expect(
      find.text('Please agree to the Terms & Conditions to continue.'),
      findsOneWidget,
    );

    final termsBox = find.byKey(const Key('terms_checkbox'));
    await tester.ensureVisible(termsBox);
    await tester.tap(termsBox);
    await tester.pump();

    await tester.enterText(find.byType(TextFormField).at(2), 'Password123!');
    await tester.enterText(find.byType(TextFormField).at(3), 'Password123!');
    await tester.ensureVisible(createBtn);
    await tester.tap(createBtn);
    await tester.pumpAndSettle();
    expect(find.text(AppMessages.duplicateEmail), findsOneWidget);
  });
}
