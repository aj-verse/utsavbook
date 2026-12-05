import 'package:intl/intl.dart';

import '../core/constants/api_constants.dart';
import '../core/network/dio_client.dart';
import '../models/booking.dart';
import '../models/inventory_item.dart';
import '../models/subscription.dart';
import '../models/vendor.dart';

class ApiService {
  final DioClient _client;

  ApiService(this._client);

  static String _formatDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

  // ---------------- AUTH ----------------

  Future<AuthResultModel> register({
    required String businessName,
    required String ownerName,
    required String phone,
    required String password,
    required String city,
    String? upiId,
    String languagePref = 'en',
  }) async {
    try {
      final res = await _client.dio.post(
        ApiConstants.register,
        data: {
          'business_name': businessName,
          'owner_name': ownerName,
          'phone': phone,
          'password': password,
          'city': city,
          'upi_id': upiId?.isNotEmpty == true ? upiId : null,
          'language_pref': languagePref,
        },
      );
      return AuthResultModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<AuthResultModel> loginWithPassword({
    required String phone,
    required String password,
  }) async {
    try {
      final res = await _client.dio.post(
        ApiConstants.login,
        data: {'phone': phone, 'password': password},
      );
      return AuthResultModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<String?> requestOtp(String phone) async {
    try {
      final res = await _client.dio.post(
        ApiConstants.requestOtp,
        data: {'phone': phone},
      );
      final map = res.data as Map<String, dynamic>;
      return map['dev_otp'] as String?;
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<AuthResultModel> verifyOtp({
    required String phone,
    required String otp,
  }) async {
    try {
      final res = await _client.dio.post(
        ApiConstants.verifyOtp,
        data: {'phone': phone, 'otp': otp},
      );
      return AuthResultModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<VendorModel> getMe() async {
    try {
      final res = await _client.dio.get(ApiConstants.me);
      return VendorModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<VendorModel> updateLanguage(String languagePref) async {
    try {
      final res = await _client.dio.patch(
        ApiConstants.me,
        data: {'language_pref': languagePref},
      );
      return VendorModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  // ---------------- SUBSCRIPTION ----------------

  Future<SubscriptionStatusModel> getSubscriptionStatus() async {
    try {
      final res = await _client.dio.get(ApiConstants.subscriptionStatus);
      return SubscriptionStatusModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<RazorpayOrderModel> createSubscriptionOrder(String planType) async {
    try {
      final res = await _client.dio.post(
        ApiConstants.createOrder,
        data: {'plan_type': planType},
      );
      return RazorpayOrderModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<SubscriptionStatusModel> verifySubscriptionPayment({
    required String planType,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async {
    try {
      final res = await _client.dio.post(
        ApiConstants.verifyPayment,
        data: {
          'plan_type': planType,
          'razorpay_order_id': razorpayOrderId,
          'razorpay_payment_id': razorpayPaymentId,
          'razorpay_signature': razorpaySignature,
        },
      );
      return SubscriptionStatusModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  // ---------------- INVENTORY ----------------

  Future<List<InventoryItemModel>> getInventory({
    String? category,
    bool includeInactive = false,
  }) async {
    try {
      final res = await _client.dio.get(
        ApiConstants.inventory,
        queryParameters: {
          if (category != null) 'category': category,
          if (includeInactive) 'include_inactive': true,
        },
      );
      return (res.data as List<dynamic>)
          .map((e) => InventoryItemModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<List<InventoryAvailabilityModel>> getAvailability({
    required DateTime startDate,
    required DateTime endDate,
    String? category,
  }) async {
    try {
      final res = await _client.dio.get(
        ApiConstants.inventoryAvailability,
        queryParameters: {
          'start_date': _formatDate(startDate),
          'end_date': _formatDate(endDate),
          if (category != null) 'category': category,
        },
      );
      final map = res.data as Map<String, dynamic>;
      return (map['items'] as List<dynamic>)
          .map((e) => InventoryAvailabilityModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<InventoryItemModel> createInventoryItem({
    required String itemName,
    String? itemNameHi,
    required String category,
    required int totalQuantity,
    required double defaultRatePerDay,
    required double damageChargePerUnit,
  }) async {
    try {
      final res = await _client.dio.post(
        ApiConstants.inventory,
        data: {
          'item_name': itemName,
          'item_name_hi': itemNameHi?.isNotEmpty == true ? itemNameHi : null,
          'category': category,
          'total_quantity': totalQuantity,
          'default_rate_per_day': defaultRatePerDay,
          'damage_charge_per_unit': damageChargePerUnit,
        },
      );
      return InventoryItemModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<InventoryItemModel> updateInventoryItem({
    required String itemId,
    required String itemName,
    String? itemNameHi,
    required String category,
    required int totalQuantity,
    required double defaultRatePerDay,
    required double damageChargePerUnit,
  }) async {
    try {
      final res = await _client.dio.put(
        '${ApiConstants.inventory}/$itemId',
        data: {
          'item_name': itemName,
          'item_name_hi': itemNameHi?.isNotEmpty == true ? itemNameHi : null,
          'category': category,
          'total_quantity': totalQuantity,
          'default_rate_per_day': defaultRatePerDay,
          'damage_charge_per_unit': damageChargePerUnit,
        },
      );
      return InventoryItemModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<InventoryItemModel> setInventoryItemActive({
    required String itemId,
    required bool isActive,
  }) async {
    try {
      final res = await _client.dio.put(
        '${ApiConstants.inventory}/$itemId',
        data: {'is_active': isActive},
      );
      return InventoryItemModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<void> deleteInventoryItem(String itemId) async {
    try {
      await _client.dio.delete('${ApiConstants.inventory}/$itemId');
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  // ---------------- BOOKINGS & DASHBOARD ----------------

  Future<DashboardSummaryModel> getDashboardSummary({DateTime? targetDate}) async {
    try {
      final res = await _client.dio.get(
        ApiConstants.dashboardSummary,
        queryParameters:
            targetDate != null ? {'target_date': _formatDate(targetDate)} : null,
      );
      return DashboardSummaryModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<List<BookingModel>> getBookings({
    String? status,
    String? customerPhone,
    DateTime? date,
  }) async {
    try {
      final res = await _client.dio.get(
        ApiConstants.bookings,
        queryParameters: {
          if (status != null) 'status': status,
          if (customerPhone != null && customerPhone.isNotEmpty)
            'customer_phone': customerPhone,
          if (date != null) 'date': _formatDate(date),
        },
      );
      return (res.data as List<dynamic>)
          .map((e) => BookingModel.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<BookingModel> createBooking({
    required String customerName,
    required String customerPhone,
    required String eventAddress,
    required DateTime startDate,
    required DateTime endDate,
    required double advancePaid,
    required String paymentMode,
    String? notes,
    required List<Map<String, dynamic>> items,
  }) async {
    try {
      final res = await _client.dio.post(
        ApiConstants.bookings,
        data: {
          'customer_name': customerName,
          'customer_phone': customerPhone,
          'event_address': eventAddress,
          'start_date': _formatDate(startDate),
          'end_date': _formatDate(endDate),
          'advance_paid': advancePaid,
          'payment_mode': paymentMode,
          'notes': notes,
          'items': items,
        },
      );
      return BookingModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<BookingModel> updateBookingItems({
    required String bookingId,
    required List<Map<String, dynamic>> items,
    String? notes,
  }) async {
    try {
      final res = await _client.dio.put(
        '${ApiConstants.bookings}/$bookingId/items',
        data: {
          'items': items,
          if (notes != null) 'notes': notes,
        },
      );
      return BookingModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<BookingModel> dispatchBooking(String bookingId) async {
    try {
      final res = await _client.dio.post('${ApiConstants.bookings}/$bookingId/dispatch');
      return BookingModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<BookingModel> returnBooking({
    required String bookingId,
    required List<Map<String, dynamic>> items,
    double extraPaymentAmount = 0.0,
    String paymentMode = 'Cash',
    String? notes,
  }) async {
    try {
      final res = await _client.dio.post(
        '${ApiConstants.bookings}/$bookingId/return',
        data: {
          'items': items,
          'extra_payment_amount': extraPaymentAmount,
          'payment_mode': paymentMode,
          'notes': notes,
        },
      );
      return BookingModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }

  Future<BookingModel> recordPayment({
    required String bookingId,
    required double amount,
    required String paymentMode,
    String? notes,
  }) async {
    try {
      final res = await _client.dio.post(
        '${ApiConstants.bookings}/$bookingId/payments',
        data: {
          'amount': amount,
          'payment_mode': paymentMode,
          'notes': notes,
        },
      );
      return BookingModel.fromJson(res.data as Map<String, dynamic>);
    } catch (e) {
      throw DioClient.unwrapError(e);
    }
  }
}
