class ApiConstants {
  ApiConstants._();

  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  static const String productionBaseUrl = 'https://utsavbook-api.onrender.com/api/v1';

  static String get baseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    return productionBaseUrl;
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
