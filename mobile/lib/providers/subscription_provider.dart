import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/subscription.dart';
import 'app_providers.dart';

class SubscriptionNotifier extends AsyncNotifier<SubscriptionStatusModel?> {
  @override
  Future<SubscriptionStatusModel?> build() async {
    final token = ref.read(localStorageProvider).accessToken;
    if (token == null || token.isEmpty) return null;
    final status = await ref.read(apiServiceProvider).getSubscriptionStatus();
    ref.read(subscriptionPaywallTriggerProvider.notifier).state = !status.isWriteAllowed;
    return status;
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      final status = await ref.read(apiServiceProvider).getSubscriptionStatus();
      ref.read(subscriptionPaywallTriggerProvider.notifier).state = !status.isWriteAllowed;
      return status;
    });
  }

  Future<RazorpayOrderModel> createOrder(String planType) {
    return ref.read(apiServiceProvider).createSubscriptionOrder(planType);
  }

  Future<void> verifyPayment({
    required String planType,
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
  }) async {
    final updated = await ref.read(apiServiceProvider).verifySubscriptionPayment(
          planType: planType,
          razorpayOrderId: razorpayOrderId,
          razorpayPaymentId: razorpayPaymentId,
          razorpaySignature: razorpaySignature,
        );
    ref.read(subscriptionPaywallTriggerProvider.notifier).state = !updated.isWriteAllowed;
    state = AsyncData(updated);
  }
}

final subscriptionProvider =
    AsyncNotifierProvider<SubscriptionNotifier, SubscriptionStatusModel?>(
  SubscriptionNotifier.new,
);
