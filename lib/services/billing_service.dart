import '../core/network/api_client.dart';
import '../models/billing_models.dart';
import '../models/user.dart';

class CheckoutInitResult {
  const CheckoutInitResult({
    required this.mode,
    this.checkoutUrl,
    required this.transaction,
  });

  final String mode; // 'paymongo' | 'paymongo_sandbox'
  final String? checkoutUrl;
  final PaymentTransactionModel transaction;
}

class CheckoutConfirmResult {
  const CheckoutConfirmResult({
    required this.paid,
    required this.transaction,
    this.user,
  });

  final bool paid;
  final PaymentTransactionModel transaction;
  final UserModel? user;
}

class CenterReviewsResult {
  const CenterReviewsResult({
    required this.items,
    required this.averageRating,
    required this.reviewCount,
  });

  final List<CenterReviewModel> items;
  final double averageRating;
  final int reviewCount;
}

class BillingService {
  BillingService({required this._apiClient});

  final ApiClient _apiClient;

  Future<BillingOverview> fetchBillingOverview() async {
    final res = await _apiClient.get<Map<String, dynamic>>('/billing/plans');
    return BillingOverview.fromJson(res.data ?? const <String, dynamic>{});
  }

  Future<CheckoutInitResult> startCheckout({
    required String kind, // 'subscription' | 'tip'
    String? planCode,
    String billingCycle = 'monthly',
    int? amountPhp,
    String paymentMethod = 'gcash',
    String? returnUrl,
  }) async {
    final res = await _apiClient.post<Map<String, dynamic>>(
      '/billing/checkout',
      data: {
        'kind': kind,
        'plan_code': ?planCode,
        'billing_cycle': billingCycle,
        'amount_php': ?amountPhp,
        'payment_method': paymentMethod,
        'return_url': ?returnUrl,
      },
    );
    final data = res.data ?? const <String, dynamic>{};
    return CheckoutInitResult(
      mode: data['mode'] as String? ?? 'paymongo_sandbox',
      checkoutUrl: data['checkout_url'] as String?,
      transaction: PaymentTransactionModel.fromJson(
        data['transaction'] as Map<String, dynamic>,
      ),
    );
  }

  Future<CheckoutConfirmResult> confirmSandboxPayment(int transactionId) async {
    final res = await _apiClient.post<Map<String, dynamic>>(
      '/billing/transactions/$transactionId/confirm-sandbox',
    );
    final data = res.data ?? const <String, dynamic>{};
    return CheckoutConfirmResult(
      paid: data['paid'] as bool? ?? false,
      transaction: PaymentTransactionModel.fromJson(
        data['transaction'] as Map<String, dynamic>,
      ),
      user: data['user'] is Map<String, dynamic>
          ? UserModel.fromJson(data['user'] as Map<String, dynamic>)
          : null,
    );
  }

  Future<CheckoutConfirmResult> verifyPayMongoPayment(int transactionId) async {
    final res = await _apiClient.post<Map<String, dynamic>>(
      '/billing/transactions/$transactionId/verify',
    );
    final data = res.data ?? const <String, dynamic>{};
    return CheckoutConfirmResult(
      paid: data['paid'] as bool? ?? false,
      transaction: PaymentTransactionModel.fromJson(
        data['transaction'] as Map<String, dynamic>,
      ),
      user: data['user'] is Map<String, dynamic>
          ? UserModel.fromJson(data['user'] as Map<String, dynamic>)
          : null,
    );
  }

  Future<List<SponsorAdModel>> fetchSponsorAds() async {
    try {
      final res = await _apiClient.get<Map<String, dynamic>>('/sponsors');
      final data = res.data;
      if (data?['ad_free'] == true) return const [];
      final list = data?['data'] as List<dynamic>? ?? const [];
      return list
          .whereType<Map<String, dynamic>>()
          .map(SponsorAdModel.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<CenterReviewsResult> fetchCenterReviews(int centerId) async {
    final res = await _apiClient.get<Map<String, dynamic>>(
      '/centers/$centerId/reviews',
    );
    final data = res.data ?? const <String, dynamic>{};
    final list = data['data'] as List<dynamic>? ?? const [];
    final meta = data['meta'] as Map<String, dynamic>? ?? const {};
    return CenterReviewsResult(
      items: list
          .whereType<Map<String, dynamic>>()
          .map(CenterReviewModel.fromJson)
          .toList(),
      averageRating: (meta['average_rating'] as num?)?.toDouble() ?? 0.0,
      reviewCount: (meta['review_count'] as num?)?.toInt() ?? 0,
    );
  }

  Future<CenterReviewModel> submitCenterFeedback({
    required int centerId,
    required String kind, // 'review' | 'complaint'
    int? rating,
    required String comment,
  }) async {
    final res = await _apiClient.post<Map<String, dynamic>>(
      '/centers/$centerId/reviews',
      data: {
        'kind': kind,
        'rating': ?rating,
        'comment': comment.trim(),
      },
    );
    return CenterReviewModel.fromJson(
      res.data!['data'] as Map<String, dynamic>,
    );
  }

  Future<List<AdminComplaintModel>> fetchAdminComplaints() async {
    final res = await _apiClient.get<Map<String, dynamic>>('/admin/complaints');
    final list = res.data?['data'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map<String, dynamic>>()
        .map(AdminComplaintModel.fromJson)
        .toList();
  }

  Future<void> resolveComplaint(int complaintId, {String? adminNote}) async {
    await _apiClient.post<Map<String, dynamic>>(
      '/admin/complaints/$complaintId/resolve',
      data: {
        if (adminNote != null && adminNote.trim().isNotEmpty)
          'admin_note': adminNote.trim(),
      },
    );
  }

  Future<EmergencyAlertModel?> fetchEmergencyAlert() async {
    try {
      final res = await _apiClient.get<Map<String, dynamic>>('/emergency-alert');
      final raw = res.data?['data'];
      if (raw is Map<String, dynamic>) {
        return EmergencyAlertModel.fromJson(raw);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<DonorImpactModel> fetchDonorImpact() async {
    final res = await _apiClient.get<Map<String, dynamic>>('/me/impact');
    return DonorImpactModel.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? const <String, dynamic>{},
    );
  }

  Future<OrgAnalyticsModel> fetchOrgAnalytics() async {
    final res = await _apiClient.get<Map<String, dynamic>>('/org/analytics');
    return OrgAnalyticsModel.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? const <String, dynamic>{},
    );
  }

  Future<AdminBusinessOverviewModel> fetchAdminBusinessOverview() async {
    final res = await _apiClient.get<Map<String, dynamic>>('/admin/business');
    return AdminBusinessOverviewModel.fromJson(
      res.data?['data'] as Map<String, dynamic>? ?? const <String, dynamic>{},
    );
  }

  Future<AdminSponsorItem> createSponsorAd({
    required String sponsorName,
    required String headline,
    required String description,
    String ctaLabel = 'Learn more',
    String targetUrl = '',
    String badgeText = 'Community Sponsor',
  }) async {
    final res = await _apiClient.post<Map<String, dynamic>>(
      '/admin/sponsors',
      data: {
        'sponsor_name': sponsorName.trim(),
        'headline': headline.trim(),
        'description': description.trim(),
        'cta_label': ctaLabel.trim(),
        'target_url': targetUrl.trim(),
        'badge_text': badgeText.trim(),
      },
    );
    return AdminSponsorItem.fromJson(
      res.data?['data'] as Map<String, dynamic>,
    );
  }

  Future<AdminSponsorItem> toggleSponsorAd(int sponsorId) async {
    final res = await _apiClient.post<Map<String, dynamic>>(
      '/admin/sponsors/$sponsorId/toggle',
    );
    return AdminSponsorItem.fromJson(
      res.data?['data'] as Map<String, dynamic>,
    );
  }

  Future<void> deleteSponsorAd(int sponsorId) async {
    await _apiClient.delete<Map<String, dynamic>>('/admin/sponsors/$sponsorId');
  }

  Future<EmergencyAlertModel> publishEmergencyAlert({
    required String title,
    required String message,
    String? barangay,
    int? centerId,
  }) async {
    final res = await _apiClient.post<Map<String, dynamic>>(
      '/admin/emergency-alert',
      data: {
        'title': title.trim(),
        'message': message.trim(),
        if (barangay != null && barangay.trim().isNotEmpty)
          'barangay': barangay.trim(),
        'center_id': ?centerId,
      },
    );
    return EmergencyAlertModel.fromJson(
      res.data?['data'] as Map<String, dynamic>,
    );
  }

  Future<void> clearEmergencyAlert(int alertId) async {
    await _apiClient.post<Map<String, dynamic>>(
      '/admin/emergency-alert/$alertId/clear',
    );
  }
}
