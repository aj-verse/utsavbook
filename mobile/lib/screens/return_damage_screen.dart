import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/localization/app_localizations.dart';
import '../core/theme/app_theme.dart';
import '../models/booking.dart';
import '../providers/app_providers.dart';
import '../providers/booking_provider.dart';
import '../widgets/quantity_input.dart';

class ReturnDamageScreen extends ConsumerStatefulWidget {
  final BookingModel booking;

  const ReturnDamageScreen({super.key, required this.booking});

  @override
  ConsumerState<ReturnDamageScreen> createState() => _ReturnDamageScreenState();
}

class _ReturnDamageScreenState extends ConsumerState<ReturnDamageScreen> {
  final Map<String, int> _returned = {};
  final Map<String, int> _damaged = {};
  final _extraPayCtrl = TextEditingController(text: '0');
  String _paymentMode = 'Cash';
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    for (final item in widget.booking.items) {
      _returned[item.id] = item.bookedQty;
      _damaged[item.id] = 0;
    }
  }

  @override
  void dispose() {
    _extraPayCtrl.dispose();
    super.dispose();
  }

  double get _estimatedDamageTotal {
    double total = 0;
    for (final item in widget.booking.items) {
      final dmg = _damaged[item.id] ?? 0;
      total += dmg * item.damageChargeApplied;
    }
    return total;
  }

  Future<void> _submitReturn() async {
    setState(() => _isSubmitting = true);
    try {
      final payloadItems = widget.booking.items
          .map((item) => {
                'booking_item_id': item.id,
                'returned_qty': _returned[item.id] ?? 0,
                'damaged_qty': _damaged[item.id] ?? 0,
              })
          .toList();

      await ref.read(bookingsProvider.notifier).returnBooking(
            bookingId: widget.booking.id,
            items: payloadItems,
            extraPaymentAmount: double.tryParse(_extraPayCtrl.text.trim()) ?? 0.0,
            paymentMode: _paymentMode,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Return & damage charges updated!'),
            backgroundColor: AppTheme.successGreen,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.dangerRed),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider);
    final t = (String k) => AppLocalizations.tr(lang, k);

    return Scaffold(
      appBar: AppBar(title: Text(t('return_check'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              title: Text(widget.booking.customerName,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('Current Balance: ₹${widget.booking.balanceAmount.toStringAsFixed(0)}'),
            ),
          ),
          const SizedBox(height: 12),
          ...widget.booking.items.map((item) {
            final ret = _returned[item.id] ?? 0;
            final dmg = _damaged[item.id] ?? 0;
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.displayName(lang)} (Booked: ${item.bookedQty})',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    Text(
                      'Damage charge: ₹${item.damageChargeApplied.toStringAsFixed(0)} / unit',
                      style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(t('returned_qty')),
                        QuantityInput(
                          value: ret,
                          maxValue: item.bookedQty - dmg,
                          onChanged: (next) {
                            setState(() => _returned[item.id] = next);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          t('damaged_qty'),
                          style: const TextStyle(color: AppTheme.dangerRed),
                        ),
                        QuantityInput(
                          value: dmg,
                          maxValue: item.bookedQty,
                          textColor: AppTheme.dangerRed,
                          onChanged: (next) {
                            setState(() {
                              _damaged[item.id] = next;
                              if (ret + next > item.bookedQty) {
                                _returned[item.id] = item.bookedQty - next;
                              }
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: 12),
          Card(
            color: AppTheme.warmCream,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(t('damage_charges'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  Text(
                    '₹${_estimatedDamageTotal.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.dangerRed,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _extraPayCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Settlement Payment (₹)'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _paymentMode,
                  items: const [
                    DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                    DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                    DropdownMenuItem(value: 'Bank', child: Text('Bank')),
                  ],
                  onChanged: (v) => setState(() => _paymentMode = v ?? 'Cash'),
                  decoration: const InputDecoration(labelText: 'Mode'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _isSubmitting ? null : _submitReturn,
            child: _isSubmitting
                ? const CircularProgressIndicator(color: Colors.white)
                : Text(t('confirm_return')),
          ),
        ],
      ),
    );
  }
}
