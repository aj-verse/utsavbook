double _toDouble(dynamic value) {
  if (value == null) return 0.0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? 0.0;
}

class PaymentModel {
  final String id;
  final String bookingId;
  final double amount;
  final String paymentMode;
  final DateTime paymentDate;
  final String? notes;

  const PaymentModel({
    required this.id,
    required this.bookingId,
    required this.amount,
    required this.paymentMode,
    required this.paymentDate,
    this.notes,
  });

  factory PaymentModel.fromJson(Map<String, dynamic> json) {
    return PaymentModel(
      id: json['id'].toString(),
      bookingId: json['booking_id'].toString(),
      amount: _toDouble(json['amount']),
      paymentMode: json['payment_mode'] as String,
      paymentDate: DateTime.parse(json['payment_date'] as String),
      notes: json['notes'] as String?,
    );
  }
}

class BookingItemModel {
  final String id;
  final String bookingId;
  final String itemId;
  final String itemName;
  final String? itemNameHi;
  final int bookedQty;
  final int returnedQty;
  final int damagedQty;
  final double rateApplied;
  final double damageChargeApplied;

  const BookingItemModel({
    required this.id,
    required this.bookingId,
    required this.itemId,
    required this.itemName,
    this.itemNameHi,
    required this.bookedQty,
    required this.returnedQty,
    required this.damagedQty,
    required this.rateApplied,
    required this.damageChargeApplied,
  });

  String displayName(String langCode) {
    if (langCode == 'hi' && itemNameHi != null && itemNameHi!.trim().isNotEmpty) {
      return itemNameHi!;
    }
    return itemName;
  }

  factory BookingItemModel.fromJson(Map<String, dynamic> json) {
    return BookingItemModel(
      id: json['id'].toString(),
      bookingId: json['booking_id'].toString(),
      itemId: json['item_id'].toString(),
      itemName: json['item_name'] as String? ?? '',
      itemNameHi: json['item_name_hi'] as String?,
      bookedQty: (json['booked_qty'] as num).toInt(),
      returnedQty: (json['returned_qty'] as num).toInt(),
      damagedQty: (json['damaged_qty'] as num).toInt(),
      rateApplied: _toDouble(json['rate_applied']),
      damageChargeApplied: _toDouble(json['damage_charge_applied']),
    );
  }
}

class BookingModel {
  final String id;
  final String vendorId;
  final String customerName;
  final String customerPhone;
  final String eventAddress;
  final DateTime startDate;
  final DateTime endDate;
  final int daysCount;
  final double totalAmount;
  final double damageCharges;
  final double advancePaid;
  final double balanceAmount;
  final String status;
  final String? notes;
  final List<BookingItemModel> items;
  final List<PaymentModel> payments;

  const BookingModel({
    required this.id,
    required this.vendorId,
    required this.customerName,
    required this.customerPhone,
    required this.eventAddress,
    required this.startDate,
    required this.endDate,
    required this.daysCount,
    required this.totalAmount,
    required this.damageCharges,
    required this.advancePaid,
    required this.balanceAmount,
    required this.status,
    this.notes,
    required this.items,
    required this.payments,
  });

  factory BookingModel.fromJson(Map<String, dynamic> json) {
    return BookingModel(
      id: json['id'].toString(),
      vendorId: json['vendor_id'].toString(),
      customerName: json['customer_name'] as String,
      customerPhone: json['customer_phone'] as String,
      eventAddress: json['event_address'] as String,
      startDate: DateTime.parse(json['start_date'] as String),
      endDate: DateTime.parse(json['end_date'] as String),
      daysCount: (json['days_count'] as num).toInt(),
      totalAmount: _toDouble(json['total_amount']),
      damageCharges: _toDouble(json['damage_charges']),
      advancePaid: _toDouble(json['advance_paid']),
      balanceAmount: _toDouble(json['balance_amount']),
      status: json['status'] as String,
      notes: json['notes'] as String?,
      items: (json['items'] as List<dynamic>? ?? [])
          .map((e) => BookingItemModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      payments: (json['payments'] as List<dynamic>? ?? [])
          .map((e) => PaymentModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class DashboardSummaryModel {
  final int todayDispatchesCount;
  final int todayReturnsCount;
  final int activeBookingsCount;
  final double pendingBalanceTotal;
  final List<BookingModel> todayDispatches;
  final List<BookingModel> todayReturns;

  const DashboardSummaryModel({
    required this.todayDispatchesCount,
    required this.todayReturnsCount,
    required this.activeBookingsCount,
    required this.pendingBalanceTotal,
    required this.todayDispatches,
    required this.todayReturns,
  });

  factory DashboardSummaryModel.fromJson(Map<String, dynamic> json) {
    return DashboardSummaryModel(
      todayDispatchesCount: (json['today_dispatches_count'] as num).toInt(),
      todayReturnsCount: (json['today_returns_count'] as num).toInt(),
      activeBookingsCount: (json['active_bookings_count'] as num).toInt(),
      pendingBalanceTotal: _toDouble(json['pending_balance_total']),
      todayDispatches: (json['today_dispatches'] as List<dynamic>? ?? [])
          .map((e) => BookingModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      todayReturns: (json['today_returns'] as List<dynamic>? ?? [])
          .map((e) => BookingModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
