enum UserRole {
  donor('donor'),
  organization('organization'),
  admin('admin');

  const UserRole(this.value);
  final String value;

  static UserRole fromString(String value) {
    return UserRole.values.firstWhere(
      (role) => role.value == value,
      orElse: () => UserRole.donor,
    );
  }
}

class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    this.avatarUrl,
    this.hasGoogleAvatar = false,
    this.isGoogleOnly = false,
    this.subscriptionPlan = 'free',
    this.subscriptionCycle,
    this.subscriptionExpiresAt,
    this.maxCenters = 1,
    this.isAdFree = false,
    this.createdAt,
  });

  final int id;
  final String name;
  final String email;
  final UserRole role;
  final String status;
  final String? avatarUrl;
  final bool hasGoogleAvatar;
  final bool isGoogleOnly;
  final String subscriptionPlan; // 'free' | 'partner_plus' | 'org_pro'
  final String? subscriptionCycle; // 'monthly' | 'annual'
  final DateTime? subscriptionExpiresAt;
  final int maxCenters;
  final bool isAdFree;
  final DateTime? createdAt;

  bool get isActive => status == 'active';
  bool get isSuspended => status == 'suspended';
  bool get isPaidPlan =>
      subscriptionPlan == 'partner_plus' || subscriptionPlan == 'org_pro';

  String get subscriptionPlanLabel {
    switch (subscriptionPlan) {
      case 'partner_plus':
        return 'Partner Plus';
      case 'org_pro':
        return 'Organization Pro';
      default:
        return 'Free';
    }
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final rawAvatar = (json['avatar_url'] as String?)?.trim();
    final role = UserRole.fromString(json['role'] as String? ?? 'donor');
    final plan = (json['subscription_plan'] as String? ?? 'free').toLowerCase();
    final maxCenters = (json['max_centers'] as num?)?.toInt() ??
        (plan == 'org_pro' ? 999 : (plan == 'partner_plus' ? 5 : 1));
    final isAdFree =
        json['is_ad_free'] as bool? ?? (plan != 'free' || role == UserRole.admin);
    return UserModel(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      role: role,
      status: json['status'] as String? ?? 'active',
      avatarUrl: (rawAvatar != null && rawAvatar.isNotEmpty) ? rawAvatar : null,
      hasGoogleAvatar: json['has_google_avatar'] as bool? ?? false,
      isGoogleOnly: json['is_google_only'] as bool? ?? false,
      subscriptionPlan: plan,
      subscriptionCycle: json['subscription_cycle'] as String?,
      subscriptionExpiresAt: json['subscription_expires_at'] != null
          ? DateTime.tryParse(json['subscription_expires_at'] as String)
          : null,
      maxCenters: maxCenters,
      isAdFree: isAdFree,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
    );
  }

  UserModel copyWith({
    String? name,
    String? email,
    UserRole? role,
    String? status,
    String? avatarUrl,
    bool clearAvatar = false,
    bool? hasGoogleAvatar,
    bool? isGoogleOnly,
    String? subscriptionPlan,
    String? subscriptionCycle,
    DateTime? subscriptionExpiresAt,
    int? maxCenters,
    bool? isAdFree,
  }) {
    return UserModel(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      status: status ?? this.status,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
      hasGoogleAvatar: hasGoogleAvatar ?? this.hasGoogleAvatar,
      isGoogleOnly: isGoogleOnly ?? this.isGoogleOnly,
      subscriptionPlan: subscriptionPlan ?? this.subscriptionPlan,
      subscriptionCycle: subscriptionCycle ?? this.subscriptionCycle,
      subscriptionExpiresAt:
          subscriptionExpiresAt ?? this.subscriptionExpiresAt,
      maxCenters: maxCenters ?? this.maxCenters,
      isAdFree: isAdFree ?? this.isAdFree,
      createdAt: createdAt,
    );
  }
}
