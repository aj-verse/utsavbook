class SubscriptionStatusModel {
  final String? id;
  final String vendorId;
  final String planType;
  final String status;
  final DateTime startDate;
  final DateTime endDate;
  final int daysRemaining;
  final bool isWriteAllowed;

  const SubscriptionStatusModel({
    this.id,
    required this.vendorId,
    required this.planType,
    required this.status,
    required this.startDate,
    required this.endDate,
    required this.daysRemaining,
    required this.isWriteAllowed,
  });

  factory SubscriptionStatusModel.fromJson(Map<String, dynamic> json) {
    return SubscriptionStatusModel(
      id: json['id']?.toString(),
      vendorId: json['vendor_id'].toString(),
      planType: json['plan_type'] as String,
      status: json['status'] as String,
      startDate: DateTime.parse(json['start_date'] as String),
      endDate: DateTime.parse(json['end_date'] as String),
      daysRemaining: (json['days_remaining'] as num).toInt(),
      isWriteAllowed: json['is_write_allowed'] as bool? ?? false,
    );
  }
}

class RazorpayOrderModel {
  final String orderId;
  final int amountPaise;
  final String currency;
  final String planType;
  final String razorpayKeyId;
  final String vendorName;
  final String vendorPhone;

  const RazorpayOrderModel({
    required this.orderId,
    required this.amountPaise,
    required this.currency,
    required this.planType,
    required this.razorpayKeyId,
    required this.vendorName,
    required this.vendorPhone,
  });

  factory RazorpayOrderModel.fromJson(Map<String, dynamic> json) {
    return RazorpayOrderModel(
      orderId: json['order_id'] as String,
      amountPaise: (json['amount_paise'] as num).toInt(),
      currency: json['currency'] as String,
      planType: json['plan_type'] as String,
      razorpayKeyId: json['razorpay_key_id'] as String,
      vendorName: json['vendor_name'] as String,
      vendorPhone: json['vendor_phone'] as String,
    );
  }
}
