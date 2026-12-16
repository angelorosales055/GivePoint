import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:givepoint/core/constants/app_messages.dart';
import 'package:givepoint/core/network/api_client.dart';
import 'package:givepoint/core/network/token_storage.dart';
import 'package:givepoint/core/theme/app_theme.dart';
import 'package:givepoint/core/utils/marker_clusterer.dart';
import 'package:givepoint/features/donor/map_screen.dart';
import 'package:givepoint/models/center_model.dart';
import 'package:givepoint/models/item_category.dart';
import 'package:givepoint/models/user.dart';
import 'package:givepoint/providers/auth_provider.dart';
import 'package:givepoint/providers/centers_provider.dart';
import 'package:givepoint/services/auth_service.dart';
import 'package:givepoint/services/centers_service.dart';
import 'package:givepoint/services/location_service.dart';
import 'package:provider/provider.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService()
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
          tokenStorage: InMemoryTokenStorage(),
        );

  @override
  Future<UserModel?> restoreSession() async => const UserModel(
        id: 2,
        name: 'Maria Santos',
        email: 'maria.santos@email.com',
        role: UserRole.donor,
        status: 'active',
      );

  @override
  Future<List<ItemCategory>> fetchItemCategories() async => const [
        ItemCategory(id: 1, name: 'Clothes'),
        ItemCategory(id: 2, name: 'Food'),
        ItemCategory(id: 3, name: 'Books'),
      ];
}

class _FakeLocationService extends LocationService {
  _FakeLocationService({required this.denyGps});
  bool denyGps;

  @override
  Future<DetectedLocation> detectCurrentLocation() async {
    if (denyGps) {
      throw LocationUnavailableException();
    }
    return super.resolveArea('UP Village, Quezon City');
  }
}

class _FakeCentersService extends CentersService {
  _FakeCentersService()
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
        );

  final List<CenterModel> sampleCenters = const [
    CenterModel(
      id: 1,
      ownerId: 3,
      name: 'Bayanihan Community Hub',
      organizationName: 'Bayanihan Collective',
      address: '24 Maginhawa Street',
      barangay: 'UP Village',
      city: 'Quezon City',
      latitude: 14.6476,
      longitude: 121.0598,
      contactNumber: '0917 555 0142',
      operatingDays: 'Monday-Saturday',
      opensAt: '09:00',
      closesAt: '17:00',
      isActive: true,
      isOpenNow: true,
      categories: [ItemCategory(id: 1, name: 'Clothes')],
      distanceKm: 0.8,
    ),
    CenterModel(
      id: 2,
      ownerId: 4,
      name: 'Kalinga Donation Center',
      organizationName: 'Kalinga Foundation',
      address: '88 Kalayaan Avenue',
      barangay: 'Diliman',
      city: 'Quezon City',
      latitude: 14.6410,
      longitude: 121.0545,
      contactNumber: '0918 555 0188',
      operatingDays: 'Monday-Saturday',
      opensAt: '08:00',
      closesAt: '18:00',
      isActive: true,
      isOpenNow: true,
      categories: [ItemCategory(id: 2, name: 'Food')],
      distanceKm: 2.4,
    ),
  ];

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
    var list = sampleCenters;
    final q = query?.trim().toLowerCase() ?? '';
    if (q.isNotEmpty) {
      list = list
          .where((c) =>
              c.name.toLowerCase().contains(q) ||
              c.city.toLowerCase().contains(q) ||
              c.barangay.toLowerCase().contains(q))
          .toList();
    }
    if (categoryIds.isNotEmpty) {
      list = list
          .where((c) => c.categories.any((cat) => categoryIds.contains(cat.id)))
          .toList();
    }
    return CentersPageResult(
      centers: list,
      total: list.length,
      currentPage: 1,
      lastPage: 1,
      radiusKm: radiusKm,
    );
  }
}

void main() {
  test('MarkerClusterer groups close centers at low zoom and separates zoomed in',
      () {
    final service = _FakeCentersService();
    final lowZoom = MarkerClusterer.cluster(service.sampleCenters, zoom: 11.0);
    expect(lowZoom.length, 1);
    expect(lowZoom.first.centers.length, 2);

    final highZoom = MarkerClusterer.cluster(service.sampleCenters, zoom: 14.5);
    expect(highZoom.length, 2);
  });

  testWidgets(
      'Denied GPS shows exact message and manual input recovers nearby centers',
      (tester) async {
    final centersProvider = CentersProvider(
      centersService: _FakeCentersService(),
      locationService: _FakeLocationService(denyGps: true),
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

    expect(find.text(AppMessages.locationUnavailable), findsOneWidget);
    final findButton = find.text('Find centers');
    expect(findButton, findsOneWidget);

    await tester.ensureVisible(findButton);
    await tester.tap(findButton);
    await tester.pumpAndSettle();

    expect(find.text('Nearby centers'), findsOneWidget);
    expect(find.text('Bayanihan Community Hub'), findsOneWidget);
    expect(find.text('Kalinga Donation Center'), findsOneWidget);
  });

  testWidgets(
      'Donor can search, validate empty filter, filter by category, and select center',
      (tester) async {
    final authProvider = AuthProvider(authService: _FakeAuthService());
    await authProvider.initialize();
    final centersProvider = CentersProvider(
      centersService: _FakeCentersService(),
      locationService: _FakeLocationService(denyGps: false),
    );

    CenterModel? tappedCenter;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider<CentersProvider>.value(value: centersProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: DonorMapScreen(
            tileLayerOverride: const SizedBox.shrink(),
            onOpenCenterDetails: (center) => tappedCenter = center,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open Filter screen and verify exact error when no item type is selected
    await tester.tap(find.byIcon(Icons.tune_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Find the right fit'), findsOneWidget);
    await tester.tap(find.text('Apply filters'));
    await tester.pump();
    expect(find.text(AppMessages.selectAtLeastOneItemType), findsOneWidget);

    // Select Food category and apply
    await tester.tap(find.text('Food'));
    await tester.pump();
    await tester.tap(find.text('Apply filters'));
    await tester.pumpAndSettle();

    expect(find.text('Kalinga Donation Center'), findsOneWidget);
    expect(find.text('Bayanihan Community Hub'), findsNothing);

    // Selecting center invokes callback and updates selectedCenter
    await tester.tap(find.text('Kalinga Donation Center'));
    await tester.pump();
    expect(tappedCenter?.name, 'Kalinga Donation Center');
    expect(centersProvider.selectedCenter?.name, 'Kalinga Donation Center');

    // Searching a nonexistent query shows exact empty-state message
    await tester.enterText(
      find.byType(TextField),
      'Nonexistent Place',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text(AppMessages.noCentersFound), findsOneWidget);
  });
}
