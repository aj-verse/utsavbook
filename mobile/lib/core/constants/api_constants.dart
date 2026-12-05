import 'package:flutter/foundation.dart';

class ApiConstants {
  ApiConstants._();

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000/api/v1';
    }
    return 'http://127.0.0.1:8000/api/v1';
  }

  // Auth
  static const String register = '/auth/register';
  static const String login = '/auth/login';
  static const String requestOtp = '/auth/otp/request';
  static const String verifyOtp = '/auth/otp/verify';
  static const String refresh = '/auth/refresh';
  static const String me = '/auth/me';

  // Subscription
  static const String subscriptionStatus = '/subscription/status';
  static const String createOrder = '/subscription/create-order';
  static const String verifyPayment = '/subscription/verify';

  // Inventory
  static const String inventory = '/inventory';
  static const String inventoryAvailability = '/inventory/availability';

  // Bookings & Dashboard
  static const String bookings = '/bookings';
  static const String dashboardSummary = '/dashboard/summary';
}
