import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:givepoint/core/constants/app_messages.dart';
import 'package:givepoint/core/network/api_client.dart';
import 'package:givepoint/core/network/token_storage.dart';
import 'package:givepoint/core/theme/app_theme.dart';
import 'package:givepoint/features/admin/admin_shell.dart';
import 'package:givepoint/features/organization/notifications_screen.dart';
import 'package:givepoint/models/app_notification.dart';
import 'package:givepoint/models/center_model.dart';
import 'package:givepoint/models/item_category.dart';
import 'package:givepoint/providers/admin_provider.dart';
import 'package:givepoint/providers/notifications_provider.dart';
import 'package:givepoint/providers/org_centers_provider.dart';
import 'package:givepoint/services/admin_service.dart';
import 'package:givepoint/services/notifications_service.dart';
import 'package:givepoint/services/org_service.dart';
import 'package:provider/provider.dart';

class _FakeAdminService extends AdminService {
  _FakeAdminService()
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
        );

  RegistrationDetailResult _pendingReg = const RegistrationDetailResult(
    center: CenterModel(
      id: 5,
      ownerId: 3,
      name: 'Bayanihan North Hub',
      organizationName: 'Bayanihan Collective',
      address: '18 Commonwealth Avenue',
      barangay: 'Batasan Hills',
      city: 'Quezon City',
      latitude: 14.6820,
      longitude: 121.0885,
      contactNumber: '0917 555 0186',
      operatingDays: 'Monday-Saturday',
      opensAt: '09:00',
      closesAt: '17:00',
      isActive: true,
      isOpenNow: false,
      registrationStatus: 'pending',
      proofFileName: 'SEC_certificate.pdf',
      hasProof: true,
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

  @override
  Future<AdminOverviewStats> fetchOverview() async {
    return AdminOverviewStats(
      pendingRegistrations:
          _pendingReg.center.registrationStatus == 'pending' ? 1 : 0,
      totalListings: 8,
      totalUsers: 5,
    );
  }

  @override
  Future<List<RegistrationDetailResult>> fetchRegistrations({
    String status = 'pending',
    String? query,
  }) async {
    if (_pendingReg.center.registrationStatus == status) {
      return [_pendingReg];
    }
    return const [];
  }

  @override
  Future<RegistrationDetailResult> fetchRegistrationDetail(int id) async =>
      _pendingReg;

  @override
  Future<Uint8List> fetchProofBytes(int centerId) async =>
      Uint8List.fromList([1, 2, 3]);

  @override
  Future<RegistrationDetailResult> approveRegistration(int id) async {
    _pendingReg = RegistrationDetailResult(
      center: _pendingReg.center.copyWith(registrationStatus: 'approved'),
      verification: _pendingReg.verification,
    );
    return _pendingReg;
  }

  @override
  Future<RegistrationDetailResult> rejectRegistration(
    int id,
    String reason,
  ) async {
    _pendingReg = RegistrationDetailResult(
      center: _pendingReg.center.copyWith(
        registrationStatus: 'rejected',
        rejectionReason: reason,
      ),
      verification: _pendingReg.verification,
    );
    return _pendingReg;
  }
}

class _FakeNotificationsService extends NotificationsService {
  _FakeNotificationsService()
      : super(
          apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
        );

  final List<AppNotification> _items = [
    const AppNotification(
      id: 1,
      userId: 3,
      centerId: 1,
      type: 'registration_approved',
      title: "You're on the map!",
      message: 'Bayanihan Community Hub was approved.',
    ),
  ];

  @override
  Future<NotificationsResult> fetchNotifications() async => NotificationsResult(
        notifications: _items,
        unreadCount: _items.where((n) => !n.isRead).length,
      );

  @override
  Future<AppNotification> markAsRead(int id) async {
    final updated = _items.first.copyWith(readAt: DateTime(2026, 11, 24));
    _items[0] = updated;
    return updated;
  }
}

void main() {
  testWidgets(
      'Admin can inspect registration, validate blank rejection reason, and approve',
      (tester) async {
    final adminProvider = AdminProvider(service: _FakeAdminService());

    await tester.pumpWidget(
      ChangeNotifierProvider<AdminProvider>.value(
        value: adminProvider,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const AdminShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Keep good connected.'), findsOneWidget);
    await tester.tap(find.text('Open review queue'));
    await tester.pumpAndSettle();

    expect(find.text('Bayanihan North Hub'), findsOneWidget);
    await tester.tap(find.text('Review registration'));
    await tester.pumpAndSettle();

    expect(find.text('Information checked'), findsOneWidget);

    // Reject with blank reason shows exact message and stays pending
    final rejectBtn = find.text('Reject with a reason');
    await tester.ensureVisible(rejectBtn);
    await tester.tap(rejectBtn);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Reject registration'));
    await tester.pump();
    expect(find.text(AppMessages.blankRejectionReason), findsOneWidget);

    await tester.tap(find.text('Keep reviewing'));
    await tester.pumpAndSettle();

    // Approve registration
    final approveBtn = find.text('Approve registration');
    await tester.ensureVisible(approveBtn);
    await tester.tap(approveBtn);
    await tester.pumpAndSettle();

    expect(find.text('Approved'), findsOneWidget);
  });

  testWidgets('NotificationsScreen shows organization registration updates',
      (tester) async {
    final notifProvider =
        NotificationsProvider(service: _FakeNotificationsService());
    final orgProvider = OrgCentersProvider(
      service: OrgService(
        apiClient: ApiClient(tokenStorage: InMemoryTokenStorage(), dio: Dio()),
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<NotificationsProvider>.value(
            value: notifProvider,
          ),
          ChangeNotifierProvider<OrgCentersProvider>.value(value: orgProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const NotificationsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text("You're on the map!"), findsOneWidget);
    expect(find.text('Bayanihan Community Hub was approved.'), findsOneWidget);
  });
}
