import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:givepoint/core/constants/app_messages.dart';
import 'package:givepoint/core/network/api_client.dart';
import 'package:givepoint/core/network/token_storage.dart';
import 'package:givepoint/core/theme/app_theme.dart';
import 'package:givepoint/features/donor/saved_centers_screen.dart';
import 'package:givepoint/models/center_model.dart';
import 'package:givepoint/models/item_category.dart';
import 'package:givepoint/providers/centers_provider.dart';
import 'package:givepoint/providers/saved_centers_provider.dart';
import 'package:givepoint/services/centers_service.dart';
import 'package:givepoint/services/location_service.dart';
import 'package:givepoint/services/saved_centers_service.dart';
import 'package:provider/provider.dart';

class _FakeSavedCentersService extends SavedCentersService {
  _FakeSavedCentersService()
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
        );

  final List<CenterModel> _saved = [
    const CenterModel(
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
      distanceKm: 1.2,
      isSaved: true,
    ),
  ];

  @override
  Future<List<CenterModel>> fetchSavedCenters({
    double? lat,
    double? lng,
  }) async {
    return List.unmodifiable(_saved);
  }

  @override
  Future<CenterModel> saveCenter(int centerId) async {
    if (_saved.any((c) => c.id == centerId)) {
      throw ApiException(
        message: AppMessages.centerAlreadySaved,
        statusCode: 409,
      );
    }
    const added = CenterModel(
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
      isSaved: true,
    );
    _saved.add(added);
    return added;
  }

  @override
  Future<void> removeSavedCenter(int centerId) async {
    _saved.removeWhere((c) => c.id == centerId);
  }
}

void main() {
  test('Save twice returns exact duplicate message', () async {
    final service = _FakeSavedCentersService();
    final provider = SavedCentersProvider(service: service);
    await provider.loadSavedCenters();

    final duplicateResult = await provider.saveCenter(provider.savedCenters.first);
    expect(duplicateResult.success, isFalse);
    expect(duplicateResult.message, AppMessages.centerAlreadySaved);
  });

  testWidgets('SavedCentersScreen displays saved list and removes center',
      (tester) async {
    final savedProvider =
        SavedCentersProvider(service: _FakeSavedCentersService());
    final centersProvider = CentersProvider(
      centersService: CentersService(
        apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
      ),
      locationService: LocationService(),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<CentersProvider>.value(value: centersProvider),
          ChangeNotifierProvider<SavedCentersProvider>.value(
            value: savedProvider,
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const SavedCentersScreen(tileLayerOverride: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Saved for later'), findsOneWidget);
    expect(find.text('Bayanihan Community Hub'), findsOneWidget);

    await tester.tap(find.byTooltip('Remove saved center'));
    await tester.pumpAndSettle();

    expect(find.text('Bayanihan Community Hub'), findsNothing);
    expect(find.text('No saved centers yet'), findsOneWidget);
  });
}
