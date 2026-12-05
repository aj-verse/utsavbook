import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/localization/app_localizations.dart';
import '../core/theme/app_theme.dart';
import '../models/booking.dart';
import '../models/inventory_item.dart';
import '../providers/app_providers.dart';
import '../providers/booking_provider.dart';
import '../providers/inventory_provider.dart';
import '../widgets/app_feedback.dart';
import '../widgets/quantity_input.dart';

class EditBookingItemsScreen extends ConsumerStatefulWidget {
  final BookingModel booking;

  const EditBookingItemsScreen({super.key, required this.booking});

  @override
  ConsumerState<EditBookingItemsScreen> createState() =>
      _EditBookingItemsScreenState();
}

class _EditBookingItemsScreenState extends ConsumerState<EditBookingItemsScreen> {
  final Map<String, int> _qtyByItemId = {};
  final Map<String, double> _rateByItemId = {};
  final Map<String, int> _initialQtyByItemId = {};
  final Map<String, int> _lockedReturnedOrDamagedByItemId = {};
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    for (final bi in widget.booking.items) {
      _qtyByItemId[bi.itemId] = bi.bookedQty;
      _initialQtyByItemId[bi.itemId] = bi.bookedQty;
      _rateByItemId[bi.itemId] = bi.rateApplied;
      _lockedReturnedOrDamagedByItemId[bi.itemId] = bi.returnedQty + bi.damagedQty;
    }
  }

  double _computeNewTotal(List<InventoryAvailabilityModel> items) {
    double total = 0;
    for (final item in items) {
      final qty = _qtyByItemId[item.itemId] ?? 0;
      if (qty > 0) {
        final rate = _rateByItemId[item.itemId] ?? item.defaultRatePerDay;
        total += qty * rate * widget.booking.daysCount;
      }
    }
    return total;
  }

  Future<void> _saveChanges(List<InventoryAvailabilityModel> items) async {
    final lang = ref.read(localeProvider);
    final payload = <Map<String, dynamic>>[];

    for (final entry in _qtyByItemId.entries) {
      if (entry.value > 0) {
        final minAllowed = _lockedReturnedOrDamagedByItemId[entry.key] ?? 0;
        if (entry.value < minAllowed) {
          AppFeedback.showWarning(
            context,
            lang == 'hi'
                ? 'मात्रा वापस/खराब संख्या ($minAllowed) से कम नहीं हो सकती।'
                : 'Quantity cannot be less than already returned/damaged ($minAllowed).',
          );
          return;
        }
        payload.add({
          'item_id': entry.key,
          'booked_qty': entry.value,
          if (_rateByItemId.containsKey(entry.key))
            'rate_applied': _rateByItemId[entry.key],
        });
      }
    }

    if (payload.isEmpty) {
      AppFeedback.showWarning(
        context,
        lang == 'hi'
            ? 'कम से कम 1 सामान चुनना ज़रूरी है।'
            : 'Booking must have at least 1 item.',
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await ref.read(bookingsProvider.notifier).updateBookingItems(
            bookingId: widget.booking.id,
            items: payload,
          );
      ref.invalidate(
        availabilityProvider(
          DateRangeQuery(widget.booking.startDate, widget.booking.endDate),
        ),
      );
      if (mounted) {
        AppFeedback.showSuccess(
          context,
          lang == 'hi'
              ? 'बुकिंग का सामान और बिल अपडेट हो गया!'
              : 'Booking items & bill updated!',
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) AppFeedback.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider);
    final t = (String k) => AppLocalizations.tr(lang, k);
    final b = widget.booking;
    final availAsync = ref.watch(
      availabilityProvider(DateRangeQuery(b.startDate, b.endDate)),
    );
    final totalPaid = b.payments.fold<double>(0.0, (s, p) => s + p.amount);

    return Scaffold(
      appBar: AppBar(title: Text(t('edit_items'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              title: Text(
                '${b.customerName} (+91 ${b.customerPhone})',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                '${DateFormat('dd MMM').format(b.startDate)} - ${DateFormat('dd MMM yyyy').format(b.endDate)} (${b.daysCount} days)\n${b.eventAddress}',
              ),
              isThreeLine: true,
            ),
          ),
          const SizedBox(height: 12),
          availAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (e, _) => Text('Error: $e'),
            data: (items) {
              final newTotal = _computeNewTotal(items);
              final newBalance =
                  (newTotal + b.damageCharges - totalPaid).clamp(0.0, double.infinity);

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...items.map((item) {
                    final currentQty = _qtyByItemId[item.itemId] ?? 0;
                    final heldByThisBooking = _initialQtyByItemId[item.itemId] ?? 0;
                    final maxAllowed = item.availableQuantity + heldByThisBooking;
                    final rate = _rateByItemId[item.itemId] ?? item.defaultRatePerDay;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.displayName(lang),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Max: $maxAllowed (${item.availableQuantity} free) • ₹${rate.toStringAsFixed(0)}/day',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: maxAllowed > 0
                                          ? AppTheme.successGreen
                                          : AppTheme.dangerRed,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            QuantityInput(
                              value: currentQty,
                              maxValue: maxAllowed,
                              onChanged: (next) {
                                setState(() => _qtyByItemId[item.itemId] = next);
                              },
                              onMaxExceeded: () {
                                AppFeedback.showWarning(
                                  context,
                                  lang == 'hi'
                                      ? '${item.displayName(lang)}: अधिकतम उपलब्ध संख्या $maxAllowed है।'
                                      : '${item.displayName(lang)}: Maximum available quantity is $maxAllowed.',
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 14),
                  Card(
                    color: AppTheme.warmCream,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(t('total_amount')),
                              Text(
                                '₹${newTotal.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Already Paid'),
                              Text('₹${totalPaid.toStringAsFixed(0)}'),
                            ],
                          ),
                          const Divider(),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                t('balance_due'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                '₹${newBalance.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                  color: AppTheme.deepMaroon,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: _isSaving ? null : () => _saveChanges(items),
                    child: _isSaving
                        ? AppFeedback.spinner()
                        : Text(t('save_changes')),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
