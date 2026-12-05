class VendorModel {
  final String id;
  final String businessName;
  final String ownerName;
  final String phone;
  final String city;
  final String? upiId;
  final String languagePref;
  final bool isActive;

  const VendorModel({
    required this.id,
    required this.businessName,
    required this.ownerName,
    required this.phone,
    required this.city,
    this.upiId,
    required this.languagePref,
    required this.isActive,
  });

  factory VendorModel.fromJson(Map<String, dynamic> json) {
    return VendorModel(
      id: json['id'].toString(),
      businessName: json['business_name'] as String,
      ownerName: json['owner_name'] as String,
      phone: json['phone'] as String,
      city: json['city'] as String,
      upiId: json['upi_id'] as String?,
      languagePref: (json['language_pref'] ?? 'en').toString(),
      isActive: json['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'business_name': businessName,
        'owner_name': ownerName,
        'phone': phone,
        'city': city,
        'upi_id': upiId,
        'language_pref': languagePref,
        'is_active': isActive,
      };
}

class AuthResultModel {
  final VendorModel vendor;
  final String accessToken;
  final String refreshToken;
  final String subscriptionStatus;
  final String planType;
  final DateTime trialOrPlanEndDate;

  const AuthResultModel({
    required this.vendor,
    required this.accessToken,
    required this.refreshToken,
    required this.subscriptionStatus,
    required this.planType,
    required this.trialOrPlanEndDate,
  });

  factory AuthResultModel.fromJson(Map<String, dynamic> json) {
    final tokens = json['tokens'] as Map<String, dynamic>;
    return AuthResultModel(
      vendor: VendorModel.fromJson(json['vendor'] as Map<String, dynamic>),
      accessToken: tokens['access_token'] as String,
      refreshToken: tokens['refresh_token'] as String,
      subscriptionStatus: json['subscription_status'] as String,
      planType: json['plan_type'] as String,
      trialOrPlanEndDate: DateTime.parse(json['trial_or_plan_end_date'] as String),
    );
  }
}
