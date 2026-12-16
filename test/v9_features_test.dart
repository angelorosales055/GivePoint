import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:givepoint/core/network/api_client.dart';
import 'package:givepoint/core/network/token_storage.dart';
import 'package:givepoint/core/theme/app_theme.dart';
import 'package:givepoint/models/billing_models.dart';
import 'package:givepoint/models/center_model.dart';
import 'package:givepoint/models/chat_models.dart';
import 'package:givepoint/models/item_category.dart';
import 'package:givepoint/providers/saved_centers_provider.dart';
import 'package:givepoint/services/offline_cache_service.dart';
import 'package:givepoint/services/saved_centers_service.dart';
import 'package:givepoint/widgets/qr_handover_badge.dart';
import 'package:givepoint/widgets/shimmer_skeleton.dart';

class _InMemoryOfflineCache extends OfflineCacheService {
  List<CenterModel> stored = const [];

  @override
  Future<void> saveSavedCenters(List<CenterModel> centers) async {
    stored = List<CenterModel>.from(centers);
  }

  @override
  Future<List<CenterModel>> readSavedCenters() async => stored;

  @override
  Future<void> clearSavedCenters() async {
    stored = const [];
  }
}

class _ToggleOfflineSavedService extends SavedCentersService {
  _ToggleOfflineSavedService({required this.sample})
      : super(apiClient: ApiClient(tokenStorage: InMemoryTokenStorage()));

  final List<CenterModel> sample;
  bool failWithOffline = false;

  @override
  Future<List<CenterModel>> fetchSavedCenters({
    double? lat,
    double? lng,
  }) async {
    if (failWithOffline) {
      throw ApiException(
        message: 'No internet',
        isConnectivityError: true,
      );
    }
    return sample;
  }
}

void main() {
  test('CenterModel preserves coverPhotoUrl and round-trips through toJson/fromJson', () {
    const center = CenterModel(
      id: 42,
      ownerId: 7,
      name: 'Talomo Community Pantry',
      organizationName: 'Davao Relief Network',
      address: 'McArthur Hwy',
      barangay: 'Talomo',
      city: 'Davao City',
      latitude: 7.0518,
      longitude: 125.5655,
      contactNumber: '09171234567',
      contactEmail: 'talomo@example.com',
      isVerifiedPartner: true,
      needsNote: 'Urgent bottled water',
      coverPhotoUrl: 'https://example.supabase.co/storage/v1/object/public/center-photos/a.jpg',
      operatingDays: 'Monday-Saturday',
      opensAt: '08:00',
      closesAt: '17:00',
      isActive: true,
      isOpenNow: true,
      categories: [ItemCategory(id: 2, name: 'Food', isUrgent: true)],
      distanceKm: 1.8,
      isSaved: true,
    );

    final restored = CenterModel.fromJson(center.toJson());
    expect(restored.id, 42);
    expect(restored.coverPhotoUrl, center.coverPhotoUrl);
    expect(restored.isVerifiedPartner, true);
    expect(restored.categories.single.isUrgent, true);
    expect(restored.isSaved, true);
  });

  test('ChatMessage parses handover_code and handover_verified_at', () {
    final msg = ChatMessage.fromJson({
      'id': 99,
      'conversation_id': 12,
      'sender_id': 2,
      'message_type': 'donation_offer',
      'body': 'Bringing 2 boxes of clothes',
      'offered_items': ['Clothes', 'Books'],
      'offer_status': 'confirmed',
      'handover_code': 'GP-7K9P2M',
      'handover_verified_at': '2026-12-15T04:00:00Z',
      'created_at': '2026-12-15T03:00:00Z',
    });

    expect(msg.isDonationOffer, true);
    expect(msg.handoverCode, 'GP-7K9P2M');
    expect(msg.handoverVerifiedAt, isNotNull);
  });

  test('v9 analytics, impact, emergency alert, and admin business models parse cleanly', () {
    final impact = DonorImpactModel.fromJson({
      'completed_donations': 3,
      'total_items_donated': 7,
      'centers_helped': 2,
      'saved_centers_count': 4,
      'reviews_count': 2,
      'tips_total_php': 100,
      'badges': [
        {
          'code': 'first_drop',
          'title': 'First Drop-Off',
          'description': 'Completed your first verified donation',
          'unlocked': true,
        },
      ],
      'recent_donations': [
        {
          'id': 1,
          'center_id': 10,
          'center_name': 'Matina Hub',
          'barangay': 'Matina',
          'items': ['Clothes'],
          'handover_code': 'GP-ABCD12',
          'verified_at': '2026-12-15T01:00:00Z',
        },
      ],
    });
    expect(impact.completedDonations, 3);
    expect(impact.badges.single.unlocked, true);
    expect(impact.recentDonations.single.handoverCode, 'GP-ABCD12');

    final analytics = OrgAnalyticsModel.fromJson({
      'total_centers': 2,
      'approved_centers': 2,
      'active_centers': 2,
      'total_conversations': 14,
      'total_offers': 10,
      'pending_offers': 2,
      'confirmed_offers': 2,
      'received_offers': 5,
      'declined_offers': 1,
      'completion_rate': 50,
      'average_rating': 4.8,
      'review_count': 5,
      'top_categories': [
        {'name': 'Food', 'count': 6},
      ],
      'recent_completed': [],
      'is_paid_plan': true,
    });
    expect(analytics.completionRate, 50);
    expect(analytics.topCategories.single.name, 'Food');

    final business = AdminBusinessOverviewModel.fromJson({
      'subscription_revenue_php': 1498,
      'tip_revenue_php': 150,
      'total_revenue_php': 1648,
      'paid_subscribers_count': 2,
      'recent_transactions': [],
      'sponsors': [],
      'active_emergency_alert': {
        'id': 5,
        'title': 'Typhoon Relief',
        'message': 'Urgent drinking water needed',
        'barangay': 'Davao City',
        'is_active': true,
        'created_at': '2026-12-15T01:00:00Z',
      },
    });
    expect(business.totalRevenuePhp, 1648);
    expect(business.activeEmergencyAlert?.barangay, 'Davao City');
  });

  test('SavedCentersProvider falls back to cached saved centers when offline', () async {
    const sampleCenter = CenterModel(
      id: 1,
      ownerId: 3,
      name: 'Offline Cached Hub',
      organizationName: 'Bayanihan Org',
      address: 'Quimpo Blvd',
      barangay: 'Matina',
      city: 'Davao City',
      latitude: 7.05,
      longitude: 125.58,
      contactNumber: '09171234567',
      operatingDays: 'Daily',
      opensAt: '08:00',
      closesAt: '18:00',
      isActive: true,
      isOpenNow: true,
      categories: [ItemCategory(id: 1, name: 'Clothes')],
      isSaved: true,
    );

    final cache = _InMemoryOfflineCache();
    final service = _ToggleOfflineSavedService(sample: const [sampleCenter]);
    final provider = SavedCentersProvider(
      service: service,
      offlineCache: cache,
    );

    // Online load populates cache
    await provider.loadSavedCenters();
    expect(provider.isOfflineCache, false);
    expect(provider.savedCenters.length, 1);
    expect(cache.stored.length, 1);

    // Simulate going offline
    service.failWithOffline = true;
    await provider.loadSavedCenters();
    expect(provider.isOfflineCache, true);
    expect(provider.errorMessage, isNull);
    expect(provider.savedCenters.single.name, 'Offline Cached Hub');
  });

  testWidgets('QrHandoverMatrix and CenterListSkeleton render cleanly', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                QrHandoverMatrix(code: 'GP-8X4M2K', size: 140),
                SizedBox(height: 16),
                CenterListSkeleton(itemCount: 2),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byType(QrHandoverMatrix), findsOneWidget);
    expect(find.byType(CenterListSkeleton), findsOneWidget);
  });
}
