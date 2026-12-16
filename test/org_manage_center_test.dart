import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:givepoint/core/constants/app_messages.dart';
import 'package:givepoint/core/network/api_client.dart';
import 'package:givepoint/core/network/token_storage.dart';
import 'package:givepoint/core/theme/app_theme.dart';
import 'package:givepoint/features/organization/center_form_screen.dart';
import 'package:givepoint/features/organization/org_dashboard_screen.dart';
import 'package:givepoint/features/organization/registration_status_screen.dart';
import 'package:givepoint/models/center_model.dart';
import 'package:givepoint/models/item_category.dart';
import 'package:givepoint/models/user.dart';
import 'package:givepoint/providers/auth_provider.dart';
import 'package:givepoint/providers/org_centers_provider.dart';
import 'package:givepoint/services/auth_service.dart';
import 'package:givepoint/services/org_service.dart';
import 'package:provider/provider.dart';

class _FakeAuthService extends AuthService {
  _FakeAuthService()
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
          tokenStorage: InMemoryTokenStorage(),
        );

  @override
  Future<UserModel?> restoreSession() async => const UserModel(
        id: 3,
        name: 'Ana Reyes',
        email: 'ana@bayanihan.org',
        role: UserRole.organization,
        status: 'active',
      );

  @override
  Future<List<ItemCategory>> fetchItemCategories() async => const [
        ItemCategory(id: 1, name: 'Clothes'),
        ItemCategory(id: 3, name: 'Books'),
      ];
}

class _FakeOrgService extends OrgService {
  _FakeOrgService({this.shouldFailLoad = false})
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
        );

  bool shouldFailLoad;
  final List<CenterModel> _centers = [
    const CenterModel(
      id: 10,
      ownerId: 3,
      name: 'Bayanihan West Hub',
      organizationName: 'Bayanihan Collective',
      address: '45 Mindanao Avenue',
      barangay: 'Project 6',
      city: 'Quezon City',
      latitude: 14.6584,
      longitude: 121.0332,
      contactNumber: '0917 555 0199',
      operatingDays: 'Monday-Saturday',
      opensAt: '09:00',
      closesAt: '17:00',
      isActive: true,
      isOpenNow: false,
      registrationStatus: 'rejected',
      rejectionReason: 'A clearer document is needed.',
      categories: [ItemCategory(id: 1, name: 'Clothes')],
    ),
    const CenterModel(
      id: 11,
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
      registrationStatus: 'approved',
      categories: [ItemCategory(id: 1, name: 'Clothes')],
    ),
  ];

  @override
  Future<List<CenterModel>> fetchMyCenters() async {
    if (shouldFailLoad) {
      throw ApiException(message: 'Network error', isConnectivityError: true);
    }
    return List.unmodifiable(_centers);
  }

  @override
  Future<CenterModel> deactivateCenter(int centerId) async {
    final idx = _centers.indexWhere((c) => c.id == centerId);
    final updated = _centers[idx].copyWith(isActive: false);
    _centers[idx] = updated;
    return updated;
  }

  @override
  Future<CenterModel> updateCenter(
    int centerId,
    CenterFormPayload payload,
  ) async {
    final idx = _centers.indexWhere((c) => c.id == centerId);
    final existing = _centers[idx];
    final updated = CenterModel(
      id: existing.id,
      ownerId: existing.ownerId,
      name: payload.name,
      organizationName: payload.organizationName,
      address: payload.address,
      barangay: payload.barangay,
      city: payload.city,
      latitude: payload.latitude,
      longitude: payload.longitude,
      contactNumber: payload.contactNumber,
      operatingDays: payload.operatingDays,
      opensAt: payload.opensAt,
      closesAt: payload.closesAt,
      isActive: existing.isActive,
      isOpenNow: existing.isOpenNow,
      registrationStatus: existing.registrationStatus == 'rejected'
          ? 'pending'
          : existing.registrationStatus,
      rejectionReason: null,
      categories: const [ItemCategory(id: 1, name: 'Clothes')],
    );
    _centers[idx] = updated;
    return updated;
  }

  @override
  Future<CenterModel> submitCenter(CenterFormPayload payload) async {
    final created = CenterModel(
      id: 99,
      ownerId: 3,
      name: payload.name,
      organizationName: payload.organizationName,
      address: payload.address,
      barangay: payload.barangay,
      city: payload.city,
      latitude: payload.latitude,
      longitude: payload.longitude,
      contactNumber: payload.contactNumber,
      operatingDays: payload.operatingDays,
      opensAt: payload.opensAt,
      closesAt: payload.closesAt,
      isActive: true,
      isOpenNow: false,
      registrationStatus: 'pending',
      proofFileName: payload.proofFile?.name,
      hasProof: true,
      categories: const [ItemCategory(id: 1, name: 'Clothes')],
    );
    _centers.insert(0, created);
    return created;
  }
}

void main() {
  testWidgets('OrgDashboard shows exact error and Retry when registrations fail',
      (tester) async {
    final auth = AuthProvider(authService: _FakeAuthService());
    await auth.initialize();
    final orgService = _FakeOrgService(shouldFailLoad: true);
    final orgProvider = OrgCentersProvider(service: orgService);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<OrgCentersProvider>.value(value: orgProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const OrgDashboardScreen(tileLayerOverride: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppMessages.unableToLoadRegistrations), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    orgService.shouldFailLoad = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Bayanihan West Hub'), findsOneWidget);
    expect(find.text('Rejected'), findsOneWidget);
  });

  testWidgets('Organization can submit a new center in 2 steps with proof',
      (tester) async {
    final auth = AuthProvider(authService: _FakeAuthService());
    await auth.initialize();
    final orgProvider = OrgCentersProvider(service: _FakeOrgService());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<OrgCentersProvider>.value(value: orgProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: CenterFormScreen(
            tileLayerOverride: const SizedBox.shrink(),
            proofPickerOverride: () async => ProofUploadFile(
              name: 'sec_certificate.pdf',
              sizeBytes: 102400,
              bytes: Uint8List.fromList([1, 2, 3, 4]),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Bayanihan North Hub');
    await tester.enterText(fields.at(1), 'Bayanihan Collective');
    await tester.enterText(fields.at(2), '18 Commonwealth Avenue');
    await tester.enterText(fields.at(3), 'Batasan Hills');
    await tester.enterText(fields.at(4), 'Quezon City');
    await tester.enterText(fields.at(5), '0917 555 0186');

    final continueBtn = find.text('Continue to items & proof');
    await tester.ensureVisible(continueBtn);
    await tester.tap(continueBtn);
    await tester.pumpAndSettle();

    expect(find.text('Items & documents'), findsOneWidget);

    await tester.tap(find.text('Clothes'));
    await tester.pump();
    await tester.tap(find.text('Upload SEC, DTI, or Barangay permit'));
    await tester.pumpAndSettle();
    expect(find.text('sec_certificate.pdf'), findsOneWidget);

    final submitBtn = find.text('Submit for review');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pumpAndSettle();

    expect(orgProvider.centers.first.name, 'Bayanihan North Hub');
    expect(orgProvider.centers.first.registrationStatus, 'pending');
  });

  testWidgets('RegistrationStatusScreen displays rejection reason',
      (tester) async {
    final orgProvider = OrgCentersProvider(service: _FakeOrgService());
    await orgProvider.loadCenters();
    final rejectedCenter = orgProvider.centers.first;

    await tester.pumpWidget(
      ChangeNotifierProvider<OrgCentersProvider>.value(
        value: orgProvider,
        child: MaterialApp(
          theme: AppTheme.light,
          home: RegistrationStatusScreen(
            centerId: rejectedCenter.id,
            initialCenter: rejectedCenter,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Rejected'), findsOneWidget);
    expect(find.text('A clearer document is needed.'), findsOneWidget);
    expect(find.text('Update & resubmit'), findsOneWidget);
  });

  testWidgets('Deactivation dialog cancel shows Action cancelled and confirm deactivates',
      (tester) async {
    final auth = AuthProvider(authService: _FakeAuthService());
    await auth.initialize();
    final orgProvider = OrgCentersProvider(service: _FakeOrgService());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<OrgCentersProvider>.value(value: orgProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const OrgDashboardScreen(tileLayerOverride: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final deactivateBtn = find.text('Deactivate');
    await tester.ensureVisible(deactivateBtn);
    await tester.tap(deactivateBtn);
    await tester.pumpAndSettle();

    expect(find.text('Pause this center?'), findsOneWidget);

    // Decline deactivation -> Action cancelled.
    await tester.tap(find.text('Keep center active'));
    await tester.pumpAndSettle();
    expect(find.text(AppMessages.actionCancelled), findsOneWidget);
    expect(find.text('Approved'), findsOneWidget);

    // Confirm deactivation -> marks Inactive
    await tester.ensureVisible(deactivateBtn);
    await tester.tap(deactivateBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deactivate center'));
    await tester.pumpAndSettle();

    expect(find.text('Inactive'), findsOneWidget);
  });

  testWidgets('CenterFormScreen validates required fields, phone, items, and proof',
      (tester) async {
    final auth = AuthProvider(authService: _FakeAuthService());
    await auth.initialize();
    final orgProvider = OrgCentersProvider(service: _FakeOrgService());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<OrgCentersProvider>.value(value: orgProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const CenterFormScreen(tileLayerOverride: SizedBox.shrink()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Empty step 1 blocks advancing
    final continueBtn = find.text('Continue to items & proof');
    await tester.ensureVisible(continueBtn);
    await tester.tap(continueBtn);
    await tester.pump();
    expect(find.text('Center name is required.'), findsOneWidget);
    expect(find.text('Contact number is required.'), findsOneWidget);

    // Invalid phone rejected inline
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Test Center');
    await tester.enterText(fields.at(1), 'Test Org');
    await tester.enterText(fields.at(2), '10 Test Street');
    await tester.enterText(fields.at(3), 'Diliman');
    await tester.enterText(fields.at(4), 'Quezon City');
    await tester.enterText(fields.at(5), '12345');
    await tester.ensureVisible(continueBtn);
    await tester.tap(continueBtn);
    await tester.pump();
    expect(
      find.text('Enter a valid Philippine mobile or landline number.'),
      findsOneWidget,
    );

    // Fix phone -> advance to Step 2
    await tester.enterText(fields.at(5), '0917 555 0101');
    await tester.ensureVisible(continueBtn);
    await tester.tap(continueBtn);
    await tester.pumpAndSettle();

    // Submitting without selecting categories shows exact Section 10 message
    final submitBtn = find.text('Submit for review');
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pump();
    expect(find.text(AppMessages.selectAtLeastOneItemType), findsOneWidget);

    // Select a category without proof -> asks for proof
    await tester.tap(find.text('Clothes'));
    await tester.pump();
    await tester.ensureVisible(submitBtn);
    await tester.tap(submitBtn);
    await tester.pump();
    expect(
      find.text('Please upload a proof of legitimacy (PDF, JPG, or PNG).'),
      findsOneWidget,
    );
  });
}
