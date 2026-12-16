import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:givepoint/core/network/api_client.dart';
import 'package:givepoint/core/network/token_storage.dart';
import 'package:givepoint/core/router/app_router.dart';
import 'package:givepoint/core/theme/app_theme.dart';
import 'package:givepoint/features/shared/upgrade_plan_screen.dart';
import 'package:givepoint/models/item_category.dart';
import 'package:givepoint/models/user.dart';
import 'package:givepoint/providers/auth_provider.dart';
import 'package:givepoint/providers/chat_provider.dart';
import 'package:givepoint/providers/notifications_provider.dart';
import 'package:givepoint/providers/org_centers_provider.dart';
import 'package:givepoint/providers/theme_provider.dart';
import 'package:givepoint/services/auth_service.dart';
import 'package:givepoint/services/chat_service.dart';
import 'package:givepoint/services/notifications_service.dart';
import 'package:givepoint/services/org_service.dart';
import 'package:provider/provider.dart';

class _FakeBillingAdapter implements HttpClientAdapter {
  bool upgraded = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final path = options.path;
    Map<String, dynamic> body = {};
    if (path == '/billing/plans') {
      body = {
        'plans': [
          {
            'code': 'free',
            'name': 'Free',
            'tagline': 'Grassroots',
            'monthly_price_php': 0,
            'annual_price_php': 0,
            'max_centers': 1,
            'ad_free': false,
            'features': ['1 verified donation center', 'Ad-supported experience'],
          },
          {
            'code': 'partner_plus',
            'name': 'Partner Plus',
            'tagline': 'Growing charities',
            'monthly_price_php': 499,
            'annual_price_php': 4990,
            'max_centers': 5,
            'ad_free': true,
            'badge': 'Most popular',
            'features': ['Up to 5 verified donation centers', 'Completely ad-free'],
          },
          {
            'code': 'org_pro',
            'name': 'Organization Pro',
            'tagline': 'Established NGOs',
            'monthly_price_php': 999,
            'annual_price_php': 9990,
            'max_centers': 999,
            'ad_free': true,
            'badge': 'Unlimited centers',
            'features': ['Unlimited donation center branches', 'Completely ad-free'],
          },
        ],
        'current_plan': upgraded ? 'partner_plus' : 'free',
        'max_centers': upgraded ? 5 : 1,
        'used_centers': 1,
        'is_ad_free': upgraded,
        'paymongo_configured': false,
        'transactions': upgraded
            ? [
                {
                  'id': 501,
                  'kind': 'subscription',
                  'plan_code': 'partner_plus',
                  'billing_cycle': 'monthly',
                  'amount_php': 499,
                  'payment_method': 'gcash',
                  'provider': 'paymongo_sandbox',
                  'status': 'paid',
                  'reference_code': 'GP-TEST-1234',
                  'created_at': '2026-12-15T04:00:00Z',
                  'paid_at': '2026-12-15T04:00:05Z',
                },
              ]
            : [],
      };
    } else if (path == '/billing/checkout') {
      body = {
        'mode': 'paymongo_sandbox',
        'checkout_url': null,
        'transaction': {
          'id': 501,
          'kind': 'subscription',
          'plan_code': 'partner_plus',
          'billing_cycle': 'monthly',
          'amount_php': 499,
          'payment_method': 'gcash',
          'provider': 'paymongo_sandbox',
          'status': 'pending',
          'reference_code': 'GP-TEST-1234',
          'created_at': '2026-12-15T04:00:00Z',
        },
      };
    } else if (path == '/billing/transactions/501/confirm-sandbox') {
      upgraded = true;
      body = {
        'paid': true,
        'transaction': {
          'id': 501,
          'kind': 'subscription',
          'plan_code': 'partner_plus',
          'billing_cycle': 'monthly',
          'amount_php': 499,
          'payment_method': 'gcash',
          'provider': 'paymongo_sandbox',
          'status': 'paid',
          'reference_code': 'GP-TEST-1234',
          'created_at': '2026-12-15T04:00:00Z',
          'paid_at': '2026-12-15T04:00:05Z',
        },
        'user': {
          'id': 2,
          'name': 'Ana Org',
          'email': 'ana@bayanihan.org',
          'role': 'organization',
          'status': 'active',
          'subscription_plan': 'partner_plus',
          'subscription_cycle': 'monthly',
          'subscription_expires_at': '2027-01-14T04:00:05Z',
          'max_centers': 5,
          'is_ad_free': true,
        },
      };
    } else if (path == '/sponsors') {
      body = {
        'ad_free': upgraded,
        'data': upgraded
            ? []
            : [
                {
                  'id': 1,
                  'sponsor_name': 'Davao Logistics',
                  'headline': 'Fast relief drop-offs',
                  'description': 'Deliver boxes across Davao City',
                  'cta_label': 'Learn more',
                  'target_url': 'https://example.com',
                  'badge_text': 'Sponsored',
                },
              ],
      };
    } else if (path == '/org/centers' || path == '/notifications' || path == '/conversations') {
      body = {'data': [], 'meta': {'unread_count': 0}};
    }

    return ResponseBody.fromString(
      jsonEncode(body),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _StubAuthService extends AuthService {
  _StubAuthService(ApiClient apiClient)
      : super(apiClient: apiClient, tokenStorage: InMemoryTokenStorage());

  @override
  Future<UserModel?> restoreSession() async => const UserModel(
        id: 2,
        name: 'Ana Org',
        email: 'ana@bayanihan.org',
        role: UserRole.organization,
        status: 'active',
        subscriptionPlan: 'free',
        maxCenters: 1,
        isAdFree: false,
      );

  @override
  Future<List<ItemCategory>> fetchItemCategories() async => const [
        ItemCategory(id: 1, name: 'Clothes'),
      ];
}

void main() {
  testWidgets('Reproduce UpgradePlanScreen checkout via GoRouter', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dio = Dio(BaseOptions(baseUrl: 'http://fake.local'));
    dio.httpClientAdapter = _FakeBillingAdapter();
    final apiClient = ApiClient(tokenStorage: InMemoryTokenStorage(), dio: dio);
    final authProvider = AuthProvider(authService: _StubAuthService(apiClient));
    await authProvider.initialize();
    final appRouter = AppRouter(authProvider);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: apiClient),
          ChangeNotifierProvider<ThemeProvider>.value(value: ThemeProvider()),
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider<OrgCentersProvider>.value(
            value: OrgCentersProvider(service: OrgService(apiClient: apiClient)),
          ),
          ChangeNotifierProvider<NotificationsProvider>.value(
            value: NotificationsProvider(
              service: NotificationsService(apiClient: apiClient),
            ),
          ),
          ChangeNotifierProvider<ChatProvider>.value(
            value: ChatProvider(service: ChatService(apiClient: apiClient)),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.dark,
          routerConfig: appRouter.router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open UpgradePlanScreen from OrgDashboardScreen
    await tester.tap(find.text('Upgrade'));
    await tester.pumpAndSettle();

    expect(find.byType(UpgradePlanScreen), findsOneWidget);

    // Scroll down to Organization Pro button too (verify zero horizontal overflow)
    await tester.scrollUntilVisible(
      find.text('Upgrade to Organization Pro'),
      200,
    );
    await tester.pumpAndSettle();

    // Scroll back to Partner Plus and tap Upgrade
    await tester.scrollUntilVisible(
      find.text('Upgrade to Partner Plus'),
      -200,
    );
    await tester.tap(find.text('Upgrade to Partner Plus'));
    await tester.pumpAndSettle();

    // Continue to PayMongo
    await tester.tap(find.text('Continue to PayMongo (₱499)'));
    await tester.pumpAndSettle();

    // Focus & edit the GCash mobile field, then confirm payment
    await tester.enterText(find.byType(TextField), '0917 888 9999');
    await tester.tap(find.text('Pay ₱499'));
    await tester.pumpAndSettle();

    // Verify Payment Confirmation receipt dialog appears with zero assertion errors!
    expect(find.text('Payment Confirmed!'), findsOneWidget);
    expect(find.text('₱499.00'), findsOneWidget);
    expect(find.text('GP-TEST-1234'), findsOneWidget);
    expect(find.text('Partner Plus (Monthly)'), findsOneWidget);
    expect(find.text('Ad-Free Unlocked'), findsOneWidget);
    expect(find.text('Copy Ref'), findsOneWidget);

    // Dismiss receipt dialog
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('Payment Confirmed!'), findsNothing);
    expect(find.text('Your current plan'), findsOneWidget);

    // Reopen receipt from Recent Payments
    await tester.scrollUntilVisible(find.text('RECENT PAYMENTS'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('GP-TEST-1234'));
    await tester.pumpAndSettle();
    expect(find.text('Payment Confirmed!'), findsOneWidget);
  });

  testWidgets('UpgradePlanScreen has zero overflows on narrow 360px phone viewport', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dio = Dio(BaseOptions(baseUrl: 'http://fake.local'));
    dio.httpClientAdapter = _FakeBillingAdapter();
    final apiClient = ApiClient(tokenStorage: InMemoryTokenStorage(), dio: dio);
    final authProvider = AuthProvider(authService: _StubAuthService(apiClient));
    await authProvider.initialize();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<ApiClient>.value(value: apiClient),
          ChangeNotifierProvider<ThemeProvider>.value(value: ThemeProvider()),
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const UpgradePlanScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Scroll through every plan card including Organization Pro
    await tester.scrollUntilVisible(
      find.text('Upgrade to Organization Pro'),
      200,
    );
    await tester.pumpAndSettle();
    expect(find.text('Upgrade to Organization Pro'), findsOneWidget);
  });
}
