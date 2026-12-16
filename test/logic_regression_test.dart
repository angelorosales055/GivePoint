import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:givepoint/core/constants/ph_locations.dart';
import 'package:givepoint/core/network/api_client.dart';
import 'package:givepoint/core/network/token_storage.dart';
import 'package:givepoint/core/theme/app_theme.dart';
import 'package:givepoint/core/utils/map_tiles.dart';
import 'package:givepoint/features/admin/admin_map_screen.dart';
import 'package:givepoint/features/admin/registration_detail_screen.dart';
import 'package:givepoint/features/donor/map_screen.dart';
import 'package:givepoint/features/organization/org_map_screen.dart';
import 'package:givepoint/models/center_model.dart';
import 'package:givepoint/models/item_category.dart';
import 'package:givepoint/models/user.dart';
import 'package:givepoint/providers/admin_provider.dart';
import 'package:givepoint/providers/auth_provider.dart';
import 'package:givepoint/providers/centers_provider.dart';
import 'package:givepoint/providers/org_centers_provider.dart';
import 'package:givepoint/providers/theme_provider.dart';
import 'package:givepoint/services/admin_service.dart';
import 'package:givepoint/services/auth_service.dart';
import 'package:givepoint/services/centers_service.dart';
import 'package:givepoint/services/location_service.dart';
import 'package:givepoint/services/org_service.dart';
import 'package:givepoint/services/routing_service.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

class _DelayedRoutingService extends RoutingService {
  final Completer<NavigationRoute> completer = Completer<NavigationRoute>();

  @override
  Future<NavigationRoute> fetchRoute({
    required LatLng origin,
    required LatLng destination,
    String profile = 'driving',
  }) {
    return completer.future;
  }
}

class _StubCentersService extends CentersService {
  _StubCentersService()
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
        );

  String? lastQuery;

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
    lastQuery = query;
    return CentersPageResult(
      centers: const [
        CenterModel(
          id: 9,
          ownerId: 3,
          name: 'Barangay Talomo Community Drop-off',
          organizationName: 'Talomo Council',
          address: 'McArthur Highway',
          barangay: 'Talomo',
          city: 'Davao City',
          latitude: 7.0518,
          longitude: 125.5655,
          contactNumber: '0917 555 0101',
          operatingDays: 'Monday-Saturday',
          opensAt: '08:00',
          closesAt: '17:00',
          isActive: true,
          isOpenNow: true,
          categories: [ItemCategory(id: 1, name: 'Clothes')],
          distanceKm: 1.1,
        ),
      ],
      total: 1,
      currentPage: 1,
      lastPage: 1,
      radiusKm: radiusKm,
    );
  }
}

class _StubLocationService extends LocationService {
  @override
  Future<DetectedLocation> detectCurrentLocation() async =>
      const DetectedLocation(
        coordinates: PhLocations.defaultCenter,
        label: PhLocations.defaultAreaLabel,
        fromGps: true,
      );
}

class _StubOAuthAuthService extends AuthService {
  _StubOAuthAuthService()
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
          tokenStorage: InMemoryTokenStorage(),
        );

  String? lastAccessToken;
  String? lastRefreshToken;
  UserRole? lastPreferredRole;

  @override
  Future<GoogleAuthResponse> verifyGoogleAccessToken({
    required String accessToken,
    String? refreshToken,
    UserRole? preferredRole,
  }) async {
    lastAccessToken = accessToken;
    lastRefreshToken = refreshToken;
    lastPreferredRole = preferredRole;
    return GoogleAuthResponse(
      needsRole: false,
      accessToken: accessToken,
      user: UserModel(
        id: 22,
        name: 'Davao Google User',
        email: 'davao.user@gmail.com',
        role: preferredRole ?? UserRole.donor,
        status: 'active',
      ),
    );
  }

  @override
  Future<List<ItemCategory>> fetchItemCategories() async => const [
        ItemCategory(id: 1, name: 'Clothes'),
        ItemCategory(id: 7, name: 'Medical supplies'),
        ItemCategory(id: 8, name: 'Pet food & supplies'),
      ];
}

void main() {
  group('PhLocations.matchPreset Davao barangay resolution', () {
    test('each Davao barangay matches its own preset and never collapses to Talomo',
        () {
      expect(
        PhLocations.matchPreset('Buhangin, Davao City')?.label,
        'Buhangin, Davao City',
      );
      expect(
        PhLocations.matchPreset('Toril, Davao City')?.label,
        'Toril, Davao City',
      );
      expect(
        PhLocations.matchPreset('Ma-a, Davao City')?.label,
        'Ma-a, Davao City',
      );
      expect(
        PhLocations.matchPreset('Maa, Davao City')?.label,
        'Ma-a, Davao City',
      );
      expect(
        PhLocations.matchPreset('Purok 35 Maharlika, Maa, Davao City')?.label,
        'Ma-a, Davao City',
      );
      expect(
        PhLocations.matchPreset('Matina Aplaya, Davao City')?.label,
        'Matina Aplaya, Davao City',
      );
      expect(
        PhLocations.matchPreset('Matina Crossing, Davao City')?.label,
        'Matina Crossing, Davao City',
      );
      expect(
        PhLocations.matchPreset('Davao City')?.label,
        'Davao City',
      );
      expect(
        PhLocations.matchPreset('Davao City', allowGenericCityFallback: false),
        isNull,
      );
      expect(
        PhLocations.matchPreset('Talomo')?.label,
        'Talomo, Davao City',
      );
    });
  });

  group('CentersProvider route race condition & state hygiene', () {
    test('clearRoute discards stale in-flight OSRM route responses', () async {
      final routing = _DelayedRoutingService();
      final provider = CentersProvider(
        centersService: _StubCentersService(),
        locationService: _StubLocationService(),
        routingService: routing,
      );
      await provider.loadCenters();
      final dest = provider.centers.first;

      final routeFuture = provider.startRouteTo(dest);
      expect(provider.isLoadingRoute, isTrue);

      // User closes the route before OSRM replies
      provider.clearRoute();
      expect(provider.routeDestination, isNull);
      expect(provider.activeRoute, isNull);

      routing.completer.complete(
        const NavigationRoute(
          points: [LatLng(7.07, 125.61), LatLng(7.05, 125.56)],
          distanceKm: 5.4,
          durationMinutes: 14,
          steps: [],
        ),
      );
      await routeFuture;

      expect(provider.routeDestination, isNull);
      expect(provider.activeRoute, isNull);
      expect(provider.isLoadingRoute, isFalse);
    });

    test('reset restores Davao City default location and label', () async {
      final provider = CentersProvider(
        centersService: _StubCentersService(),
        locationService: _StubLocationService(),
      );
      await provider.setManualArea('Toril, Davao City');
      expect(provider.areaLabel, 'Toril, Davao City');

      provider.reset();
      expect(provider.areaLabel, PhLocations.defaultAreaLabel);
      expect(provider.currentLocation, PhLocations.defaultCenter);
    });
  });

  group('AuthProvider OAuth URI handling (Web & Android deep links)', () {
    test('parses Android deep link access_token, refresh_token & preferred_role',
        () async {
      final service = _StubOAuthAuthService();
      final auth = AuthProvider(authService: service);

      final uri = Uri.parse(
        'givepoint://login-callback?preferred_role=organization#access_token=jwt_abc&refresh_token=ref_xyz&token_type=bearer',
      );
      expect(AuthProvider.hasOAuthPayload(uri), isTrue);

      final ok = await auth.handleGoogleOAuthUri(uri);
      expect(ok, isTrue);
      expect(service.lastAccessToken, 'jwt_abc');
      expect(service.lastRefreshToken, 'ref_xyz');
      expect(service.lastPreferredRole, UserRole.organization);
      expect(auth.user?.role, UserRole.organization);
    });

    test('surfaces error_description when Google sign-in is cancelled',
        () async {
      final auth = AuthProvider(authService: _StubOAuthAuthService());
      final uri = Uri.parse(
        'http://localhost:5555/#error=access_denied&error_description=User+cancelled+sign+in',
      );
      expect(AuthProvider.hasOAuthPayload(uri), isTrue);

      final ok = await auth.handleGoogleOAuthUri(uri);
      expect(ok, isFalse);
      expect(auth.errorMessage, 'User cancelled sign in');
    });
  });

  test('ThemeProvider switches cleanly between light and dark mode', () async {
    final theme = ThemeProvider();
    expect(theme.themeMode, ThemeMode.light);
    await theme.setThemeMode(ThemeMode.dark);
    expect(theme.isDarkMode, isTrue);
    await theme.toggleTheme();
    expect(theme.isDarkMode, isFalse);
  });

  test('UserModel parses avatar_url, has_google_avatar, and is_google_only', () {
    final user = UserModel.fromJson(const {
      'id': 6,
      'name': 'Sample Donor',
      'email': 'sample.donor@example.com',
      'role': 'donor',
      'status': 'active',
      'avatar_url': 'https://lh3.googleusercontent.com/a/sample=s96-c',
      'has_google_avatar': true,
      'is_google_only': true,
    });
    expect(user.avatarUrl, 'https://lh3.googleusercontent.com/a/sample=s96-c');
    expect(user.hasGoogleAvatar, isTrue);
    expect(user.isGoogleOnly, isTrue);

    final cleared = user.copyWith(clearAvatar: true, isGoogleOnly: false);
    expect(cleared.avatarUrl, isNull);
    expect(cleared.isGoogleOnly, isFalse);
  });

  test('MapTiles uses zero-API-key free tile URLs across all map styles', () {
    final street = MapTiles.buildTileLayer(style: MapLayerStyle.street) as TileLayer;
    final sat = MapTiles.buildTileLayer(style: MapLayerStyle.satellite) as TileLayer;
    final dark = MapTiles.buildTileLayer(style: MapLayerStyle.dark) as TileLayer;

    expect(street.urlTemplate, contains('tile.openstreetmap.org'));
    expect(sat.urlTemplate, contains('arcgisonline.com'));
    expect(dark.urlTemplate, contains('tile.openstreetmap.org'));
    expect(dark.urlTemplate, isNot(contains('cartocdn')));
    expect(dark.tileBuilder, isNotNull);
  });

  testWidgets('DonorMapScreen search bar keeps typed text and triggers search',
      (tester) async {
    final centersService = _StubCentersService();
    final centersProvider = CentersProvider(
      centersService: centersService,
      locationService: _StubLocationService(),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<CentersProvider>.value(
        value: centersProvider,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const DonorMapScreen(tileLayerOverride: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final searchField = find.byType(TextField);
    expect(searchField, findsOneWidget);

    await tester.enterText(searchField, 'Talomo');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();

    final tf = tester.widget<TextField>(searchField);
    expect(tf.controller?.text, 'Talomo');
    expect(centersService.lastQuery, 'Talomo');

    // Dragging the Nearby centers sheet header up/down resizes cleanly without error
    final sheetHeader = find.text('Nearby centers');
    expect(sheetHeader, findsOneWidget);
    final initialY = tester.getTopLeft(sheetHeader).dy;
    await tester.drag(sheetHeader, const Offset(0, -180));
    await tester.pumpAndSettle();
    final expandedY = tester.getTopLeft(sheetHeader).dy;
    expect(expandedY, lessThan(initialY));

    await tester.drag(sheetHeader, const Offset(0, 260));
    await tester.pumpAndSettle();
    final collapsedY = tester.getTopLeft(sheetHeader).dy;
    expect(collapsedY, greaterThan(expandedY));
  });

  testWidgets(
      'RegistrationDetailScreen renders non-clickable Confirmed and Rejected buttons',
      (tester) async {
    final approvedReg = const RegistrationDetailResult(
      center: CenterModel(
        id: 11,
        ownerId: 3,
        name: 'Barangay Talomo Hub',
        organizationName: 'Talomo Council',
        address: 'McArthur Highway',
        barangay: 'Talomo',
        city: 'Davao City',
        latitude: 7.0518,
        longitude: 125.5655,
        contactNumber: '0917 555 0101',
        operatingDays: 'Monday-Saturday',
        opensAt: '08:00',
        closesAt: '17:00',
        isActive: true,
        isOpenNow: true,
        registrationStatus: 'approved',
        categories: [ItemCategory(id: 1, name: 'Clothes')],
      ),
      verification: RegistrationVerification(
        passed: true,
        requiredDetailsComplete: true,
        contactFormatValid: true,
        operatingHoursValid: true,
        proofAttached: true,
        noDuplicateFound: true,
      ),
    );

    final rejectedReg = RegistrationDetailResult(
      center: approvedReg.center.copyWith(
        registrationStatus: 'rejected',
        rejectionReason: 'Incomplete proof document',
      ),
      verification: approvedReg.verification,
    );

    final adminProvider = AdminProvider(
      service: _StubAdminMapService(detail: approvedReg),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AdminProvider>.value(
        value: adminProvider,
        child: MaterialApp(
          theme: AppTheme.light,
          home: RegistrationDetailScreen(initialRegistration: approvedReg),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Approve registration'), findsNothing);
    final confirmedFinder = find.widgetWithText(
      ElevatedButton,
      'Confirmed (Approved)',
    );
    expect(confirmedFinder, findsOneWidget);
    expect(tester.widget<ElevatedButton>(confirmedFinder).onPressed, isNull);

    final rejectedProvider = AdminProvider(
      service: _StubAdminMapService(detail: rejectedReg),
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<AdminProvider>.value(
        value: rejectedProvider,
        child: MaterialApp(
          theme: AppTheme.light,
          home: RegistrationDetailScreen(
            key: const ValueKey('rejected-reg'),
            initialRegistration: rejectedReg,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Reject with a reason'), findsNothing);
    final rejectedFinder = find.widgetWithText(
      ElevatedButton,
      'Rejected (Closed)',
    );
    expect(rejectedFinder, findsOneWidget);
    expect(tester.widget<ElevatedButton>(rejectedFinder).onPressed, isNull);
  });

  testWidgets('AdminMapScreen and OrgMapScreen render live maps with filters',
      (tester) async {
    final adminProvider = AdminProvider(
      service: _StubAdminMapService(
        detail: null,
        listings: const [
          CenterModel(
            id: 1,
            ownerId: 3,
            name: 'SPMC Davao Medical Drop-off',
            organizationName: 'Davao Med Aid',
            address: 'J.P. Laurel Ave',
            barangay: 'Bajada',
            city: 'Davao City',
            latitude: 7.0942,
            longitude: 125.6197,
            contactNumber: '0917 555 0101',
            operatingDays: 'Monday-Saturday',
            opensAt: '08:00',
            closesAt: '17:00',
            isActive: true,
            isOpenNow: true,
            registrationStatus: 'approved',
            categories: [ItemCategory(id: 7, name: 'Medical supplies')],
          ),
        ],
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<AdminProvider>.value(
        value: adminProvider,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: const AdminMapScreen(tileLayerOverride: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Admin Live Map'), findsOneWidget);
    expect(find.text('All (1)'), findsOneWidget);
    expect(find.text('Approved (1)'), findsOneWidget);

    final orgProvider = OrgCentersProvider(service: _StubOrgMapService());
    await tester.pumpWidget(
      ChangeNotifierProvider<OrgCentersProvider>.value(
        value: orgProvider,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const OrgMapScreen(tileLayerOverride: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Davao Live Map'), findsOneWidget);
    expect(find.text('All Davao (1)'), findsOneWidget);
    expect(find.text('My centers (1)'), findsOneWidget);
  });
}

class _StubAdminMapService extends AdminService {
  _StubAdminMapService({this.detail, this.listings = const []})
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
        );

  final RegistrationDetailResult? detail;
  final List<CenterModel> listings;

  @override
  Future<RegistrationDetailResult> fetchRegistrationDetail(int id) async =>
      detail!;

  @override
  Future<List<CenterModel>> fetchListings({
    String? status,
    String? query,
  }) async =>
      listings;
}

class _StubOrgMapService extends OrgService {
  _StubOrgMapService()
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
        );

  static const _sample = CenterModel(
    id: 2,
    ownerId: 3,
    name: 'Davao Pet Rescue Hub',
    organizationName: 'Paws Davao',
    address: 'Matina Crossing',
    barangay: 'Matina',
    city: 'Davao City',
    latitude: 7.0575,
    longitude: 125.5824,
    contactNumber: '0917 555 0102',
    operatingDays: 'Monday-Saturday',
    opensAt: '09:00',
    closesAt: '18:00',
    isActive: true,
    isOpenNow: true,
    registrationStatus: 'approved',
    categories: [ItemCategory(id: 8, name: 'Pet food & supplies')],
  );

  @override
  Future<List<CenterModel>> fetchMyCenters() async => const [_sample];

  @override
  Future<List<CenterModel>> fetchApprovedMapCenters() async => const [_sample];
}
