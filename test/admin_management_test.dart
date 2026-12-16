import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:givepoint/core/constants/app_messages.dart';
import 'package:givepoint/core/network/api_client.dart';
import 'package:givepoint/core/network/token_storage.dart';
import 'package:givepoint/core/theme/app_theme.dart';
import 'package:givepoint/features/admin/listings_management_screen.dart';
import 'package:givepoint/features/admin/users_management_screen.dart';
import 'package:givepoint/models/center_model.dart';
import 'package:givepoint/models/item_category.dart';
import 'package:givepoint/models/user.dart';
import 'package:givepoint/providers/admin_provider.dart';
import 'package:givepoint/providers/auth_provider.dart';
import 'package:givepoint/services/admin_service.dart';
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
        id: 1,
        name: 'GivePoint Admin',
        email: 'admin@givepoint.ph',
        role: UserRole.admin,
        status: 'active',
      );

  @override
  Future<List<ItemCategory>> fetchItemCategories() async => const [
        ItemCategory(id: 1, name: 'Clothes'),
      ];
}

class _FakeManagementAdminService extends AdminService {
  _FakeManagementAdminService()
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
        );

  final List<CenterModel> _listings = [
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
      registrationStatus: 'approved',
      categories: [ItemCategory(id: 1, name: 'Clothes')],
    ),
  ];

  final List<UserModel> _users = [
    const UserModel(
      id: 1,
      name: 'GivePoint Admin',
      email: 'admin@givepoint.ph',
      role: UserRole.admin,
      status: 'active',
    ),
    const UserModel(
      id: 2,
      name: 'Maria Santos',
      email: 'maria.santos@email.com',
      role: UserRole.donor,
      status: 'active',
    ),
  ];

  @override
  Future<AdminOverviewStats> fetchOverview() async => AdminOverviewStats(
        pendingRegistrations: 0,
        totalListings: _listings.length,
        totalUsers: _users.length,
      );

  @override
  Future<List<CenterModel>> fetchListings({
    String status = 'all',
    String? query,
  }) async =>
      List.unmodifiable(_listings);

  @override
  Future<void> removeListing(int id) async {
    _listings.removeWhere((c) => c.id == id);
  }

  @override
  Future<CenterModel> updateListing(int id, CenterFormPayload payload) async {
    final idx = _listings.indexWhere((c) => c.id == id);
    final existing = _listings[idx];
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
      registrationStatus: existing.registrationStatus,
      categories: const [ItemCategory(id: 1, name: 'Clothes')],
    );
    _listings[idx] = updated;
    return updated;
  }

  @override
  Future<List<UserModel>> fetchUsers({
    String role = 'all',
    String? query,
  }) async =>
      List.unmodifiable(_users);

  @override
  Future<UserModel> suspendUser(int id) async {
    final idx = _users.indexWhere((u) => u.id == id);
    _users[idx] = _users[idx].copyWith(status: 'suspended');
    return _users[idx];
  }

  @override
  Future<UserModel> reactivateUser(int id) async {
    final idx = _users.indexWhere((u) => u.id == id);
    _users[idx] = _users[idx].copyWith(status: 'active');
    return _users[idx];
  }

  @override
  Future<void> deleteUser(int id) async {
    _users.removeWhere((u) => u.id == id);
  }
}

void main() {
  testWidgets(
      'ListingsManagementScreen cancel shows Action cancelled and confirm removes',
      (tester) async {
    final auth = AuthProvider(authService: _FakeAuthService());
    await auth.initialize();
    final admin = AdminProvider(service: _FakeManagementAdminService());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<AdminProvider>.value(value: admin),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ListingsManagementScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bayanihan Community Hub'), findsOneWidget);

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Remove this listing?'), findsOneWidget);

    // Cancel removal -> Action cancelled.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text(AppMessages.actionCancelled), findsOneWidget);
    expect(find.text('Bayanihan Community Hub'), findsOneWidget);

    // Confirm removal -> listing disappears
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove listing'));
    await tester.pumpAndSettle();
    expect(find.text('Bayanihan Community Hub'), findsNothing);
  });

  testWidgets(
      'UsersManagementScreen protects own admin account and supports suspend/reactivate/delete',
      (tester) async {
    final auth = AuthProvider(authService: _FakeAuthService());
    await auth.initialize();
    final admin = AdminProvider(service: _FakeManagementAdminService());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<AdminProvider>.value(value: admin),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const UsersManagementScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppMessages.cannotChangeOwnAccount), findsOneWidget);

    await tester.tap(find.text('Suspend'));
    await tester.pumpAndSettle();
    expect(find.text('Suspended'), findsOneWidget);
    expect(find.text('Reactivate'), findsOneWidget);

    await tester.tap(find.text('Reactivate'));
    await tester.pumpAndSettle();
    expect(find.text('Suspend'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text(AppMessages.actionCancelled), findsOneWidget);
    expect(find.text('Maria Santos'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.text('Maria Santos'), findsNothing);
  });

  testWidgets('ListingsManagementScreen opens Edit listing and saves changes',
      (tester) async {
    final auth = AuthProvider(authService: _FakeAuthService());
    await auth.initialize();
    final admin = AdminProvider(service: _FakeManagementAdminService());

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ChangeNotifierProvider<AdminProvider>.value(value: admin),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ListingsManagementScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Edit listing'));
    await tester.pumpAndSettle();
    expect(find.text('Save changes'), findsOneWidget);

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Bayanihan Community Hub Edited',
    );
    final saveBtn = find.text('Save changes');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.text('Bayanihan Community Hub Edited'), findsOneWidget);
  });
}
