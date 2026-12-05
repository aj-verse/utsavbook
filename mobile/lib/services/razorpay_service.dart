import 'package:flutter/foundation.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../models/subscription.dart';

class RazorpayService {
  Razorpay? _razorpay;

  static bool get isNativeCheckoutSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  void init({
    required void Function(PaymentSuccessResponse) onSuccess,
    required void Function(PaymentFailureResponse) onError,
    required void Function(ExternalWalletResponse) onExternalWallet,
  }) {
    if (!isNativeCheckoutSupported) return;
    _razorpay = Razorpay()
      ..on(Razorpay.EVENT_PAYMENT_SUCCESS, onSuccess)
      ..on(Razorpay.EVENT_PAYMENT_ERROR, onError)
      ..on(Razorpay.EVENT_EXTERNAL_WALLET, onExternalWallet);
  }

  void openCheckout(RazorpayOrderModel order) {
    final rzp = _razorpay;
    if (rzp == null) {
      throw UnsupportedError('Native Razorpay SDK is only available on Android and iOS.');
    }
    final options = {
      'key': order.razorpayKeyId,
      'amount': order.amountPaise,
      'name': 'UtsavBook',
      'order_id': order.orderId,
      'description': order.planType == 'yearly_4999'
          ? 'Annual Subscription (₹4,999/year)'
          : 'Monthly Subscription (₹499/month)',
      'prefill': {
        'contact': order.vendorPhone,
        'name': order.vendorName,
      },
      'theme': {'color': '#D97706'},
    };
    rzp.open(options);
  }

  void dispose() {
    _razorpay?.clear();
  }
}
