import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../core/localization/app_localizations.dart';
import '../core/theme/app_theme.dart';
import '../models/subscription.dart';
import '../providers/app_providers.dart';
import '../providers/auth_provider.dart';
import '../providers/subscription_provider.dart';
import '../services/razorpay_service.dart';

class PaywallScreen extends ConsumerStatefulWidget {
  final bool allowBack;

  const PaywallScreen({super.key, this.allowBack = true});

  @override
  ConsumerState<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends ConsumerState<PaywallScreen> {
  final RazorpayService _razorpayService = RazorpayService();
  String? _activePlan;
  RazorpayOrderModel? _pendingOrder;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _razorpayService.init(
      onSuccess: _onPaymentSuccess,
      onError: _onPaymentError,
      onExternalWallet: (_) {},
    );
  }

  @override
  void dispose() {
    _razorpayService.dispose();
    super.dispose();
  }

  Future<void> _startCheckout(String planType) async {
    setState(() {
      _isLoading = true;
      _activePlan = planType;
    });
    try {
      final order = await ref.read(subscriptionProvider.notifier).createOrder(planType);
      _pendingOrder = order;

      if (RazorpayService.isNativeCheckoutSupported &&
          !order.orderId.startsWith('order_dev_')) {
        _razorpayService.openCheckout(order);
      } else {
        if (!mounted) return;
        setState(() => _isLoading = false);
        await _showWebOrDevCheckoutDialog(planType, order);
        return;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.dangerRed),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showWebOrDevCheckoutDialog(
    String planType,
    RazorpayOrderModel order,
  ) async {
    String method = 'UPI (GPay / PhonePe)';
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.lock, color: AppTheme.primarySaffron),
              SizedBox(width: 8),
              Text('Razorpay Checkout'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                order.planType == 'yearly_4999'
                    ? 'Yearly Plan — ₹4,999'
                    : 'Monthly Plan — ₹499',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.deepMaroon,
                ),
              ),
              const SizedBox(height: 6),
              Text('Order ID: ${order.orderId}', style: const TextStyle(fontSize: 12)),
              Text('Account: ${order.vendorName} (+91 ${order.vendorPhone})',
                  style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: method,
                items: const [
                  DropdownMenuItem(
                    value: 'UPI (GPay / PhonePe)',
                    child: Text('UPI (GPay / PhonePe)'),
                  ),
                  DropdownMenuItem(
                    value: 'Debit / Credit Card',
                    child: Text('Debit / Credit Card'),
                  ),
                  DropdownMenuItem(
                    value: 'NetBanking',
                    child: Text('NetBanking'),
                  ),
                ],
                onChanged: (v) => setDialogState(() => method = v ?? method),
                decoration: const InputDecoration(labelText: 'Payment Method'),
              ),
              if (order.orderId.startsWith('order_dev_'))
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text(
                    'Test Mode: Simulates Razorpay verification on local dev server.',
                    style: TextStyle(fontSize: 11, color: AppTheme.textMuted),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(
                'Pay ₹${(order.amountPaise / 100).toStringAsFixed(0)}',
              ),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true) {
      await _verifyAndActivate(
        planType: planType,
        orderId: order.orderId,
        paymentId: 'pay_${DateTime.now().millisecondsSinceEpoch}',
        signature: 'dev_verified_signature',
      );
    }
  }

  Future<void> _onPaymentSuccess(PaymentSuccessResponse response) async {
    if (_activePlan == null || _pendingOrder == null) return;
    await _verifyAndActivate(
      planType: _activePlan!,
      orderId: response.orderId ?? _pendingOrder!.orderId,
      paymentId: response.paymentId ?? '',
      signature: response.signature ?? '',
    );
  }

  Future<void> _verifyAndActivate({
    required String planType,
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    setState(() => _isLoading = true);
    try {
      await ref.read(subscriptionProvider.notifier).verifyPayment(
            planType: planType,
            razorpayOrderId: orderId,
            razorpayPaymentId: paymentId,
            razorpaySignature: signature,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Subscription activated successfully!'),
            backgroundColor: AppTheme.successGreen,
          ),
        );
        if (widget.allowBack && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.dangerRed),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onPaymentError(PaymentFailureResponse response) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Payment failed: ${response.message ?? "Cancelled"}'),
        backgroundColor: AppTheme.dangerRed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider);
    final t = (String k) => AppLocalizations.tr(lang, k);
    final subAsync = ref.watch(subscriptionProvider);
    final isCurrentlyActive = subAsync.valueOrNull?.isWriteAllowed == true;

    return Scaffold(
      backgroundColor: AppTheme.warmCream,
      appBar: AppBar(
        automaticallyImplyLeading: widget.allowBack,
        title: Text(
          isCurrentlyActive ? t('renew_now') : t('subscription_expired_title'),
        ),
        actions: [
          IconButton(
            tooltip: t('logout'),
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authProvider.notifier).logout(),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.workspace_premium, size: 64, color: AppTheme.primarySaffron),
            const SizedBox(height: 12),
            Text(
              isCurrentlyActive
                  ? (lang == 'hi' ? 'अपना प्लान अपग्रेड करें' : 'Upgrade Your Plan')
                  : t('subscription_expired_title'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppTheme.deepMaroon,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              t('subscription_expired_desc'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.textMuted),
            ),
            if (subAsync.valueOrNull != null) ...[
              const SizedBox(height: 12),
              Center(
                child: Chip(
                  label: Text(
                    'Plan: ${subAsync.valueOrNull!.planType} • Status: ${subAsync.valueOrNull!.status} (${subAsync.valueOrNull!.daysRemaining}d left)',
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            _PlanCard(
              title: t('monthly_plan'),
              price: '₹499 / month',
              features: const [
                'Unlimited Bookings & Double-Booking Guard',
                'WhatsApp PDF Bills & Quotations',
                'Return & Damage Settlement Tracker',
              ],
              buttonText: t('pay_499'),
              isHighlighted: false,
              isLoading: _isLoading,
              onPressed: () => _startCheckout('monthly_499'),
            ),
            const SizedBox(height: 16),
            _PlanCard(
              title: t('yearly_plan'),
              price: '₹4,999 / year',
              badge: 'SAVE ₹989',
              features: const [
                'Everything in Monthly Plan for 12 Months',
                'Priority Support in Hindi & English',
                'Best Value for Seasonal Tent Houses',
              ],
              buttonText: t('pay_4999'),
              isHighlighted: true,
              isLoading: _isLoading,
              onPressed: () => _startCheckout('yearly_4999'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  final String title;
  final String price;
  final String? badge;
  final List<String> features;
  final String buttonText;
  final bool isHighlighted;
  final bool isLoading;
  final VoidCallback onPressed;

  const _PlanCard({
    required this.title,
    required this.price,
    this.badge,
    required this.features,
    required this.buttonText,
    required this.isHighlighted,
    required this.isLoading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isHighlighted ? AppTheme.primarySaffron : const Color(0xFFE5E7EB),
          width: isHighlighted ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.successGreen,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      badge!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              price,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppTheme.deepMaroon,
              ),
            ),
            const SizedBox(height: 12),
            for (final f in features)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, size: 18, color: AppTheme.successGreen),
                    const SizedBox(width: 8),
                    Expanded(child: Text(f, style: const TextStyle(fontSize: 13))),
                  ],
                ),
              ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: isLoading ? null : onPressed,
              child: Text(buttonText),
            ),
          ],
        ),
      ),
    );
  }
}
