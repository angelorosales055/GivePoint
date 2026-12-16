import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:givepoint/core/constants/app_messages.dart';
import 'package:givepoint/core/network/api_client.dart';
import 'package:givepoint/core/network/token_storage.dart';
import 'package:givepoint/core/theme/app_theme.dart';
import 'package:givepoint/features/donor/center_details_screen.dart';
import 'package:givepoint/models/center_model.dart';
import 'package:givepoint/models/item_category.dart';
import 'package:givepoint/services/centers_service.dart';
import 'package:givepoint/services/device_launcher_service.dart';

class _FakeLauncherService extends DeviceLauncherService {
  String? lastDirectionsLabel;
  String? lastCalledPhone;

  @override
  Future<bool> openDirections({
    required double latitude,
    required double longitude,
    required String label,
  }) async {
    lastDirectionsLabel = label;
    return true;
  }

  @override
  Future<bool> callPhone(String phoneNumber) async {
    lastCalledPhone = phoneNumber;
    return true;
  }
}

class _FakeDetailService extends CentersService {
  _FakeDetailService({this.throwNotFound = false})
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
        );

  final bool throwNotFound;

  @override
  Future<CenterModel> fetchCenterDetail(
    int id, {
    double? lat,
    double? lng,
  }) async {
    if (throwNotFound) {
      throw ApiException(
        message: AppMessages.centerNoLongerAvailable,
        statusCode: 404,
      );
    }
    return const CenterModel(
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
      contactEmail: 'ana@bayanihan.org',
      needsNote: 'Urgently need clean blankets and storybooks.',
      operatingDays: 'Monday-Saturday',
      opensAt: '09:00',
      closesAt: '17:00',
      isActive: true,
      isOpenNow: true,
      categories: [
        ItemCategory(id: 1, name: 'Clothes', isUrgent: true),
        ItemCategory(id: 3, name: 'Books'),
      ],
      distanceKm: 1.2,
    );
  }
}

void main() {
  const sampleCenter = CenterModel(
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
    categories: [
      ItemCategory(id: 1, name: 'Clothes'),
      ItemCategory(id: 3, name: 'Books'),
    ],
    distanceKm: 1.2,
  );

  testWidgets('Displays details, Open now badge, directions and call triggers',
      (tester) async {
    final launcher = _FakeLauncherService();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CenterDetailsScreen(
          initialCenter: sampleCenter,
          centersServiceOverride: _FakeDetailService(),
          launcherServiceOverride: launcher,
          tileLayerOverride: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bayanihan Community Hub'), findsOneWidget);
    expect(find.text('Open now'), findsOneWidget);
    expect(find.text('24 Maginhawa Street'), findsOneWidget);
    expect(find.text('0917 555 0142'), findsOneWidget);
    expect(find.text('ana@bayanihan.org'), findsOneWidget);
    expect(find.text('Clothes · Urgent'), findsOneWidget);
    expect(find.text('Books'), findsOneWidget);
    expect(find.text('Message center'), findsOneWidget);

    // Selecting an item chip updates the Message button counter
    await tester.ensureVisible(find.text('Books'));
    await tester.tap(find.text('Books'));
    await tester.pump();
    expect(find.text('Message (1)'), findsOneWidget);

    await tester.ensureVisible(find.text('Get directions'));
    await tester.tap(find.text('Get directions'));
    await tester.pump();
    expect(launcher.lastDirectionsLabel, 'Bayanihan Community Hub');

    // Tapping the phone info row still triggers dialing cleanly
    await tester.ensureVisible(find.text('0917 555 0142'));
    await tester.tap(find.text('0917 555 0142'));
    await tester.pump();
    expect(launcher.lastCalledPhone, '0917 555 0142');
  });

  testWidgets('Unavailable center shows exact message and pops back',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CenterDetailsScreen(
                      initialCenter: sampleCenter,
                      centersServiceOverride:
                          _FakeDetailService(throwNotFound: true),
                      tileLayerOverride: const SizedBox.shrink(),
                    ),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text(AppMessages.centerNoLongerAvailable), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
  });
}
