import 'item_category.dart';

class CenterOwnerSummary {
  const CenterOwnerSummary({
    required this.id,
    required this.name,
    required this.email,
  });

  final int id;
  final String name;
  final String email;

  factory CenterOwnerSummary.fromJson(Map<String, dynamic> json) {
    return CenterOwnerSummary(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
    );
  }
}

class CenterModel {
  const CenterModel({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.organizationName,
    required this.address,
    required this.barangay,
    required this.city,
    required this.latitude,
    required this.longitude,
    required this.contactNumber,
    this.contactEmail,
    this.isVerifiedPartner = false,
    this.needsNote,
    this.coverPhotoUrl,
    required this.operatingDays,
    required this.opensAt,
    required this.closesAt,
    required this.isActive,
    required this.isOpenNow,
    required this.categories,
    this.distanceKm,
    this.isSaved = false,
    this.registrationStatus = 'approved',
    this.rejectionReason,
    this.proofFileName,
    this.hasProof = false,
    this.reviewedAt,
    this.createdAt,
    this.updatedAt,
    this.owner,
  });

  final int id;
  final int ownerId;
  final String name;
  final String organizationName;
  final String address;
  final String barangay;
  final String city;
  final double latitude;
  final double longitude;
  final String contactNumber;
  final String? contactEmail;
  final bool isVerifiedPartner;
  final String? needsNote;
  final String? coverPhotoUrl;
  final String operatingDays;
  final String opensAt;
  final String closesAt;
  final bool isActive;
  final bool isOpenNow;
  final List<ItemCategory> categories;
  final double? distanceKm;
  final bool isSaved;
  final String registrationStatus;
  final String? rejectionReason;
  final String? proofFileName;
  final bool hasProof;
  final DateTime? reviewedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final CenterOwnerSummary? owner;

  String get areaLabel => '$barangay, $city';
  String get fullAddress => '$address, Brgy. $barangay, $city';

  String get formattedHours =>
      '$operatingDays · ${_formatTime(opensAt)}–${_formatTime(closesAt)}';

  String get displayStatus {
    if (!isActive) return 'inactive';
    return registrationStatus;
  }

  static String _formatTime(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return hhmm;
    final hour = int.tryParse(parts[0]) ?? 0;
    final minute = int.tryParse(parts[1]) ?? 0;
    final suffix = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    final minStr = minute == 0 ? '' : ':${minute.toString().padLeft(2, '0')}';
    return '$displayHour$minStr $suffix';
  }

  factory CenterModel.fromJson(Map<String, dynamic> json) {
    final rawCategories = json['categories'] as List<dynamic>? ?? const [];
    return CenterModel(
      id: (json['id'] as num).toInt(),
      ownerId: (json['owner_id'] as num?)?.toInt() ?? 0,
      name: json['name'] as String? ?? '',
      organizationName: json['organization_name'] as String? ?? '',
      address: json['address'] as String? ?? '',
      barangay: json['barangay'] as String? ?? '',
      city: json['city'] as String? ?? '',
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      contactNumber: json['contact_number'] as String? ?? '',
      contactEmail: (json['contact_email'] as String?)?.trim().isNotEmpty == true
          ? (json['contact_email'] as String).trim()
          : (json['owner'] is Map<String, dynamic>
              ? ((json['owner'] as Map<String, dynamic>)['email'] as String?)
              : null),
      isVerifiedPartner: json['is_verified_partner'] as bool? ?? false,
      needsNote: (json['needs_note'] as String?)?.trim().isNotEmpty == true
          ? (json['needs_note'] as String).trim()
          : null,
      coverPhotoUrl:
          (json['cover_photo_url'] as String?)?.trim().isNotEmpty == true
              ? (json['cover_photo_url'] as String).trim()
              : null,
      operatingDays: json['operating_days'] as String? ?? '',
      opensAt: json['opens_at'] as String? ?? '09:00',
      closesAt: json['closes_at'] as String? ?? '17:00',
      isActive: json['is_active'] as bool? ?? true,
      isOpenNow: json['is_open_now'] as bool? ?? false,
      categories: rawCategories
          .whereType<Map<String, dynamic>>()
          .map(ItemCategory.fromJson)
          .toList(),
      distanceKm: (json['distance'] as num?)?.toDouble(),
      isSaved: json['is_saved'] as bool? ?? false,
      registrationStatus: json['registration_status'] as String? ?? 'approved',
      rejectionReason: json['rejection_reason'] as String?,
      proofFileName: json['proof_file_name'] as String?,
      hasProof: json['has_proof'] as bool? ?? false,
      reviewedAt: json['reviewed_at'] != null
          ? DateTime.tryParse(json['reviewed_at'] as String)
          : null,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'] as String)
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'] as String)
          : null,
      owner: json['owner'] is Map<String, dynamic>
          ? CenterOwnerSummary.fromJson(json['owner'] as Map<String, dynamic>)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'owner_id': ownerId,
        'name': name,
        'organization_name': organizationName,
        'address': address,
        'barangay': barangay,
        'city': city,
        'latitude': latitude,
        'longitude': longitude,
        'contact_number': contactNumber,
        'contact_email': ?contactEmail,
        'is_verified_partner': isVerifiedPartner,
        'needs_note': ?needsNote,
        'cover_photo_url': ?coverPhotoUrl,
        'operating_days': operatingDays,
        'opens_at': opensAt,
        'closes_at': closesAt,
        'is_active': isActive,
        'is_open_now': isOpenNow,
        'categories': categories.map((c) => c.toJson()).toList(),
        'distance': ?distanceKm,
        'is_saved': isSaved,
        'registration_status': registrationStatus,
        'rejection_reason': ?rejectionReason,
        'proof_file_name': ?proofFileName,
        'has_proof': hasProof,
      };

  CenterModel copyWith({
    bool? isSaved,
    bool? isActive,
    String? registrationStatus,
    String? rejectionReason,
    String? coverPhotoUrl,
  }) {
    return CenterModel(
      id: id,
      ownerId: ownerId,
      name: name,
      organizationName: organizationName,
      address: address,
      barangay: barangay,
      city: city,
      latitude: latitude,
      longitude: longitude,
      contactNumber: contactNumber,
      contactEmail: contactEmail,
      isVerifiedPartner: isVerifiedPartner,
      needsNote: needsNote,
      coverPhotoUrl: coverPhotoUrl ?? this.coverPhotoUrl,
      operatingDays: operatingDays,
      opensAt: opensAt,
      closesAt: closesAt,
      isActive: isActive ?? this.isActive,
      isOpenNow: isOpenNow,
      categories: categories,
      distanceKm: distanceKm,
      isSaved: isSaved ?? this.isSaved,
      registrationStatus: registrationStatus ?? this.registrationStatus,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      proofFileName: proofFileName,
      hasProof: hasProof,
      reviewedAt: reviewedAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      owner: owner,
    );
  }
}
