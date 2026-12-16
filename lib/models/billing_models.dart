class SubscriptionPlanInfo {
  const SubscriptionPlanInfo({
    required this.code,
    required this.name,
    required this.tagline,
    required this.monthlyPricePhp,
    required this.annualPricePhp,
    required this.maxCenters,
    required this.adFree,
    this.badge,
    required this.features,
  });

  final String code;
  final String name;
  final String tagline;
  final int monthlyPricePhp;
  final int annualPricePhp;
  final int maxCenters;
  final bool adFree;
  final String? badge;
  final List<String> features;

  factory SubscriptionPlanInfo.fromJson(Map<String, dynamic> json) {
    final rawFeatures = json['features'] as List<dynamic>? ?? const [];
    return SubscriptionPlanInfo(
      code: json['code'] as String? ?? 'free',
      name: json['name'] as String? ?? 'Free',
      tagline: json['tagline'] as String? ?? '',
      monthlyPricePhp: (json['monthly_price_php'] as num?)?.toInt() ?? 0,
      annualPricePhp: (json['annual_price_php'] as num?)?.toInt() ?? 0,
      maxCenters: (json['max_centers'] as num?)?.toInt() ?? 1,
      adFree: json['ad_free'] as bool? ?? false,
      badge: json['badge'] as String?,
      features: rawFeatures.map((e) => e.toString()).toList(),
    );
  }
}

class PaymentTransactionModel {
  const PaymentTransactionModel({
    required this.id,
    required this.kind,
    this.planCode,
    this.billingCycle,
    required this.amountPhp,
    required this.paymentMethod,
    required this.provider,
    this.checkoutUrl,
    required this.status,
    required this.referenceCode,
    required this.createdAt,
    this.paidAt,
  });

  final int id;
  final String kind; // 'subscription' | 'tip'
  final String? planCode;
  final String? billingCycle;
  final int amountPhp;
  final String paymentMethod;
  final String provider; // 'paymongo' | 'paymongo_sandbox'
  final String? checkoutUrl;
  final String status; // 'pending' | 'paid' | 'failed' | 'cancelled'
  final String referenceCode;
  final DateTime createdAt;
  final DateTime? paidAt;

  bool get isPaid => status == 'paid';
  bool get isSandbox => provider == 'paymongo_sandbox';

  factory PaymentTransactionModel.fromJson(Map<String, dynamic> json) {
    return PaymentTransactionModel(
      id: (json['id'] as num).toInt(),
      kind: json['kind'] as String? ?? 'subscription',
      planCode: json['plan_code'] as String?,
      billingCycle: json['billing_cycle'] as String?,
      amountPhp: (json['amount_php'] as num?)?.toInt() ?? 0,
      paymentMethod: json['payment_method'] as String? ?? 'gcash',
      provider: json['provider'] as String? ?? 'paymongo_sandbox',
      checkoutUrl: json['checkout_url'] as String?,
      status: json['status'] as String? ?? 'pending',
      referenceCode: json['reference_code'] as String? ?? '',
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
      paidAt: json['paid_at'] != null
          ? DateTime.tryParse(json['paid_at'] as String)
          : null,
    );
  }
}

class BillingOverview {
  const BillingOverview({
    required this.plans,
    required this.currentPlan,
    this.subscriptionCycle,
    this.subscriptionExpiresAt,
    required this.maxCenters,
    required this.usedCenters,
    required this.isAdFree,
    required this.paymongoConfigured,
    required this.transactions,
  });

  final List<SubscriptionPlanInfo> plans;
  final String currentPlan;
  final String? subscriptionCycle;
  final DateTime? subscriptionExpiresAt;
  final int maxCenters;
  final int usedCenters;
  final bool isAdFree;
  final bool paymongoConfigured;
  final List<PaymentTransactionModel> transactions;

  factory BillingOverview.fromJson(Map<String, dynamic> json) {
    final rawPlans = json['plans'] as List<dynamic>? ?? const [];
    final rawTxs = json['transactions'] as List<dynamic>? ?? const [];
    return BillingOverview(
      plans: rawPlans
          .whereType<Map<String, dynamic>>()
          .map(SubscriptionPlanInfo.fromJson)
          .toList(),
      currentPlan: json['current_plan'] as String? ?? 'free',
      subscriptionCycle: json['subscription_cycle'] as String?,
      subscriptionExpiresAt: json['subscription_expires_at'] != null
          ? DateTime.tryParse(json['subscription_expires_at'] as String)
          : null,
      maxCenters: (json['max_centers'] as num?)?.toInt() ?? 1,
      usedCenters: (json['used_centers'] as num?)?.toInt() ?? 0,
      isAdFree: json['is_ad_free'] as bool? ?? false,
      paymongoConfigured: json['paymongo_configured'] as bool? ?? false,
      transactions: rawTxs
          .whereType<Map<String, dynamic>>()
          .map(PaymentTransactionModel.fromJson)
          .toList(),
    );
  }
}

class SponsorAdModel {
  const SponsorAdModel({
    required this.id,
    required this.sponsorName,
    required this.headline,
    required this.description,
    required this.ctaLabel,
    required this.targetUrl,
    required this.badgeText,
  });

  final int id;
  final String sponsorName;
  final String headline;
  final String description;
  final String ctaLabel;
  final String targetUrl;
  final String badgeText;

  factory SponsorAdModel.fromJson(Map<String, dynamic> json) {
    return SponsorAdModel(
      id: (json['id'] as num).toInt(),
      sponsorName: json['sponsor_name'] as String? ?? 'Community Partner',
      headline: json['headline'] as String? ?? '',
      description: json['description'] as String? ?? '',
      ctaLabel: json['cta_label'] as String? ?? 'Learn more',
      targetUrl: json['target_url'] as String? ?? 'https://www.lalamove.com/en-ph/',
      badgeText: json['badge_text'] as String? ?? 'Sponsored',
    );
  }
}

class CenterReviewModel {
  const CenterReviewModel({
    required this.id,
    required this.centerId,
    required this.userId,
    required this.authorName,
    this.authorAvatarUrl,
    required this.kind,
    this.rating,
    required this.comment,
    required this.status,
    this.adminNote,
    required this.createdAt,
  });

  final int id;
  final int centerId;
  final int userId;
  final String authorName;
  final String? authorAvatarUrl;
  final String kind; // 'review' | 'complaint'
  final int? rating;
  final String comment;
  final String status; // 'open' | 'resolved'
  final String? adminNote;
  final DateTime createdAt;

  bool get isComplaint => kind == 'complaint';

  factory CenterReviewModel.fromJson(Map<String, dynamic> json) {
    final avatar = (json['author_avatar_url'] as String?)?.trim();
    return CenterReviewModel(
      id: (json['id'] as num).toInt(),
      centerId: (json['center_id'] as num).toInt(),
      userId: (json['user_id'] as num).toInt(),
      authorName: json['author_name'] as String? ?? 'GivePoint Donor',
      authorAvatarUrl: (avatar != null && avatar.isNotEmpty) ? avatar : null,
      kind: json['kind'] as String? ?? 'review',
      rating: (json['rating'] as num?)?.toInt(),
      comment: json['comment'] as String? ?? '',
      status: json['status'] as String? ?? 'open',
      adminNote: json['admin_note'] as String?,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class AdminComplaintModel {
  const AdminComplaintModel({
    required this.id,
    required this.centerId,
    required this.centerName,
    required this.organizationName,
    required this.authorName,
    required this.authorEmail,
    required this.comment,
    required this.status,
    this.adminNote,
    required this.createdAt,
  });

  final int id;
  final int centerId;
  final String centerName;
  final String organizationName;
  final String authorName;
  final String authorEmail;
  final String comment;
  final String status;
  final String? adminNote;
  final DateTime createdAt;

  bool get isResolved => status == 'resolved';

  factory AdminComplaintModel.fromJson(Map<String, dynamic> json) {
    return AdminComplaintModel(
      id: (json['id'] as num).toInt(),
      centerId: (json['center_id'] as num).toInt(),
      centerName: json['center_name'] as String? ?? 'Donation Center',
      organizationName: json['organization_name'] as String? ?? '',
      authorName: json['author_name'] as String? ?? 'Donor',
      authorEmail: json['author_email'] as String? ?? '',
      comment: json['comment'] as String? ?? '',
      status: json['status'] as String? ?? 'open',
      adminNote: json['admin_note'] as String?,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class EmergencyAlertModel {
  const EmergencyAlertModel({
    required this.id,
    required this.title,
    required this.message,
    this.barangay,
    this.centerId,
    required this.isActive,
    required this.createdAt,
  });

  final int id;
  final String title;
  final String message;
  final String? barangay;
  final int? centerId;
  final bool isActive;
  final DateTime createdAt;

  factory EmergencyAlertModel.fromJson(Map<String, dynamic> json) {
    final brgy = (json['barangay'] as String?)?.trim();
    return EmergencyAlertModel(
      id: (json['id'] as num).toInt(),
      title: json['title'] as String? ?? '',
      message: json['message'] as String? ?? '',
      barangay: (brgy != null && brgy.isNotEmpty) ? brgy : null,
      centerId: (json['center_id'] as num?)?.toInt(),
      isActive: json['is_active'] as bool? ?? true,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class DonorBadgeModel {
  const DonorBadgeModel({
    required this.code,
    required this.title,
    required this.description,
    required this.unlocked,
  });

  final String code;
  final String title;
  final String description;
  final bool unlocked;

  factory DonorBadgeModel.fromJson(Map<String, dynamic> json) {
    return DonorBadgeModel(
      code: json['code'] as String? ?? '',
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      unlocked: json['unlocked'] as bool? ?? false,
    );
  }
}

class DonorRecentDonationModel {
  const DonorRecentDonationModel({
    required this.id,
    required this.centerId,
    required this.centerName,
    required this.barangay,
    required this.items,
    this.handoverCode,
    required this.verifiedAt,
  });

  final int id;
  final int centerId;
  final String centerName;
  final String barangay;
  final List<String> items;
  final String? handoverCode;
  final DateTime verifiedAt;

  factory DonorRecentDonationModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? const [];
    return DonorRecentDonationModel(
      id: (json['id'] as num).toInt(),
      centerId: (json['center_id'] as num?)?.toInt() ?? 0,
      centerName: json['center_name'] as String? ?? 'Donation Center',
      barangay: json['barangay'] as String? ?? 'Davao City',
      items: rawItems.map((e) => e.toString()).toList(),
      handoverCode: json['handover_code'] as String?,
      verifiedAt: DateTime.tryParse(json['verified_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class DonorImpactModel {
  const DonorImpactModel({
    required this.completedDonations,
    required this.totalItemsDonated,
    required this.centersHelped,
    required this.savedCentersCount,
    required this.reviewsCount,
    required this.tipsTotalPhp,
    required this.badges,
    required this.recentDonations,
  });

  final int completedDonations;
  final int totalItemsDonated;
  final int centersHelped;
  final int savedCentersCount;
  final int reviewsCount;
  final int tipsTotalPhp;
  final List<DonorBadgeModel> badges;
  final List<DonorRecentDonationModel> recentDonations;

  factory DonorImpactModel.fromJson(Map<String, dynamic> json) {
    final rawBadges = json['badges'] as List<dynamic>? ?? const [];
    final rawRecent = json['recent_donations'] as List<dynamic>? ?? const [];
    return DonorImpactModel(
      completedDonations: (json['completed_donations'] as num?)?.toInt() ?? 0,
      totalItemsDonated: (json['total_items_donated'] as num?)?.toInt() ?? 0,
      centersHelped: (json['centers_helped'] as num?)?.toInt() ?? 0,
      savedCentersCount: (json['saved_centers_count'] as num?)?.toInt() ?? 0,
      reviewsCount: (json['reviews_count'] as num?)?.toInt() ?? 0,
      tipsTotalPhp: (json['tips_total_php'] as num?)?.toInt() ?? 0,
      badges: rawBadges
          .whereType<Map<String, dynamic>>()
          .map(DonorBadgeModel.fromJson)
          .toList(),
      recentDonations: rawRecent
          .whereType<Map<String, dynamic>>()
          .map(DonorRecentDonationModel.fromJson)
          .toList(),
    );
  }
}

class OrgCategoryStat {
  const OrgCategoryStat({required this.name, required this.count});

  final String name;
  final int count;

  factory OrgCategoryStat.fromJson(Map<String, dynamic> json) {
    return OrgCategoryStat(
      name: json['name'] as String? ?? '',
      count: (json['count'] as num?)?.toInt() ?? 0,
    );
  }
}

class OrgCompletedDonationModel {
  const OrgCompletedDonationModel({
    required this.id,
    required this.centerName,
    required this.donorName,
    required this.items,
    this.handoverCode,
    required this.verifiedAt,
  });

  final int id;
  final String centerName;
  final String donorName;
  final List<String> items;
  final String? handoverCode;
  final DateTime verifiedAt;

  factory OrgCompletedDonationModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] as List<dynamic>? ?? const [];
    return OrgCompletedDonationModel(
      id: (json['id'] as num).toInt(),
      centerName: json['center_name'] as String? ?? 'Donation Center',
      donorName: json['donor_name'] as String? ?? 'Donor',
      items: rawItems.map((e) => e.toString()).toList(),
      handoverCode: json['handover_code'] as String?,
      verifiedAt: DateTime.tryParse(json['verified_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class OrgAnalyticsModel {
  const OrgAnalyticsModel({
    required this.totalCenters,
    required this.approvedCenters,
    required this.activeCenters,
    required this.totalConversations,
    required this.totalOffers,
    required this.pendingOffers,
    required this.confirmedOffers,
    required this.receivedOffers,
    required this.declinedOffers,
    required this.completionRate,
    required this.averageRating,
    required this.reviewCount,
    required this.topCategories,
    required this.recentCompleted,
    required this.isPaidPlan,
  });

  final int totalCenters;
  final int approvedCenters;
  final int activeCenters;
  final int totalConversations;
  final int totalOffers;
  final int pendingOffers;
  final int confirmedOffers;
  final int receivedOffers;
  final int declinedOffers;
  final int completionRate;
  final double averageRating;
  final int reviewCount;
  final List<OrgCategoryStat> topCategories;
  final List<OrgCompletedDonationModel> recentCompleted;
  final bool isPaidPlan;

  factory OrgAnalyticsModel.fromJson(Map<String, dynamic> json) {
    final rawTop = json['top_categories'] as List<dynamic>? ?? const [];
    final rawCompleted = json['recent_completed'] as List<dynamic>? ?? const [];
    return OrgAnalyticsModel(
      totalCenters: (json['total_centers'] as num?)?.toInt() ?? 0,
      approvedCenters: (json['approved_centers'] as num?)?.toInt() ?? 0,
      activeCenters: (json['active_centers'] as num?)?.toInt() ?? 0,
      totalConversations: (json['total_conversations'] as num?)?.toInt() ?? 0,
      totalOffers: (json['total_offers'] as num?)?.toInt() ?? 0,
      pendingOffers: (json['pending_offers'] as num?)?.toInt() ?? 0,
      confirmedOffers: (json['confirmed_offers'] as num?)?.toInt() ?? 0,
      receivedOffers: (json['received_offers'] as num?)?.toInt() ?? 0,
      declinedOffers: (json['declined_offers'] as num?)?.toInt() ?? 0,
      completionRate: (json['completion_rate'] as num?)?.toInt() ?? 0,
      averageRating: (json['average_rating'] as num?)?.toDouble() ?? 0.0,
      reviewCount: (json['review_count'] as num?)?.toInt() ?? 0,
      topCategories: rawTop
          .whereType<Map<String, dynamic>>()
          .map(OrgCategoryStat.fromJson)
          .toList(),
      recentCompleted: rawCompleted
          .whereType<Map<String, dynamic>>()
          .map(OrgCompletedDonationModel.fromJson)
          .toList(),
      isPaidPlan: json['is_paid_plan'] as bool? ?? false,
    );
  }
}

class AdminTransactionItem {
  const AdminTransactionItem({
    required this.id,
    required this.kind,
    this.planCode,
    this.billingCycle,
    required this.amountPhp,
    required this.paymentMethod,
    required this.provider,
    required this.status,
    required this.referenceCode,
    required this.userName,
    required this.userEmail,
    required this.createdAt,
    this.paidAt,
  });

  final int id;
  final String kind;
  final String? planCode;
  final String? billingCycle;
  final int amountPhp;
  final String paymentMethod;
  final String provider;
  final String status;
  final String referenceCode;
  final String userName;
  final String userEmail;
  final DateTime createdAt;
  final DateTime? paidAt;

  bool get isPaid => status == 'paid';

  factory AdminTransactionItem.fromJson(Map<String, dynamic> json) {
    return AdminTransactionItem(
      id: (json['id'] as num).toInt(),
      kind: json['kind'] as String? ?? 'subscription',
      planCode: json['plan_code'] as String?,
      billingCycle: json['billing_cycle'] as String?,
      amountPhp: (json['amount_php'] as num?)?.toInt() ?? 0,
      paymentMethod: json['payment_method'] as String? ?? 'gcash',
      provider: json['provider'] as String? ?? 'paymongo_sandbox',
      status: json['status'] as String? ?? 'pending',
      referenceCode: json['reference_code'] as String? ?? '',
      userName: json['user_name'] as String? ?? 'GivePoint User',
      userEmail: json['user_email'] as String? ?? '',
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ??
          DateTime.now(),
      paidAt: json['paid_at'] != null
          ? DateTime.tryParse(json['paid_at'] as String)
          : null,
    );
  }
}

class AdminSponsorItem {
  const AdminSponsorItem({
    required this.id,
    required this.sponsorName,
    required this.headline,
    required this.description,
    required this.ctaLabel,
    required this.targetUrl,
    required this.badgeText,
    required this.isActive,
  });

  final int id;
  final String sponsorName;
  final String headline;
  final String description;
  final String ctaLabel;
  final String targetUrl;
  final String badgeText;
  final bool isActive;

  factory AdminSponsorItem.fromJson(Map<String, dynamic> json) {
    return AdminSponsorItem(
      id: (json['id'] as num).toInt(),
      sponsorName: json['sponsor_name'] as String? ?? 'Sponsor',
      headline: json['headline'] as String? ?? '',
      description: json['description'] as String? ?? '',
      ctaLabel: json['cta_label'] as String? ?? 'Learn more',
      targetUrl: json['target_url'] as String? ?? '',
      badgeText: json['badge_text'] as String? ?? 'Community Sponsor',
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class AdminBusinessOverviewModel {
  const AdminBusinessOverviewModel({
    required this.subscriptionRevenuePhp,
    required this.tipRevenuePhp,
    required this.totalRevenuePhp,
    required this.paidSubscribersCount,
    required this.recentTransactions,
    required this.sponsors,
    this.activeEmergencyAlert,
  });

  final int subscriptionRevenuePhp;
  final int tipRevenuePhp;
  final int totalRevenuePhp;
  final int paidSubscribersCount;
  final List<AdminTransactionItem> recentTransactions;
  final List<AdminSponsorItem> sponsors;
  final EmergencyAlertModel? activeEmergencyAlert;

  factory AdminBusinessOverviewModel.fromJson(Map<String, dynamic> json) {
    final rawTxs = json['recent_transactions'] as List<dynamic>? ?? const [];
    final rawSponsors = json['sponsors'] as List<dynamic>? ?? const [];
    return AdminBusinessOverviewModel(
      subscriptionRevenuePhp:
          (json['subscription_revenue_php'] as num?)?.toInt() ?? 0,
      tipRevenuePhp: (json['tip_revenue_php'] as num?)?.toInt() ?? 0,
      totalRevenuePhp: (json['total_revenue_php'] as num?)?.toInt() ?? 0,
      paidSubscribersCount:
          (json['paid_subscribers_count'] as num?)?.toInt() ?? 0,
      recentTransactions: rawTxs
          .whereType<Map<String, dynamic>>()
          .map(AdminTransactionItem.fromJson)
          .toList(),
      sponsors: rawSponsors
          .whereType<Map<String, dynamic>>()
          .map(AdminSponsorItem.fromJson)
          .toList(),
      activeEmergencyAlert: json['active_emergency_alert'] is Map<String, dynamic>
          ? EmergencyAlertModel.fromJson(
              json['active_emergency_alert'] as Map<String, dynamic>,
            )
          : null,
    );
  }
}
