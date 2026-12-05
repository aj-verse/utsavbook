class ApiException implements Exception {
  final int? statusCode;
  final String errorCode;
  final String message;
  final Map<String, dynamic>? details;

  const ApiException({
    this.statusCode,
    required this.errorCode,
    required this.message,
    this.details,
  });

  bool get isSubscriptionExpired =>
      statusCode == 402 || errorCode == 'SUBSCRIPTION_EXPIRED';

  bool get isInsufficientStock =>
      statusCode == 409 || errorCode == 'INSUFFICIENT_STOCK';

  @override
  String toString() => message;
}
