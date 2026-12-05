import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';

import '../core/localization/app_localizations.dart';
import '../core/theme/app_theme.dart';
import '../models/booking.dart';
import '../providers/app_providers.dart';
import '../providers/booking_provider.dart';
import '../providers/inventory_provider.dart';
import '../widgets/app_feedback.dart';
import 'bill_preview_screen.dart';
import 'create_booking_screen.dart';
import 'edit_booking_items_screen.dart';
import 'return_damage_screen.dart';

class CalendarBookingsScreen extends ConsumerStatefulWidget {
  const CalendarBookingsScreen({super.key});

  @override
  ConsumerState<CalendarBookingsScreen> createState() => _CalendarBookingsScreenState();
}

class _CalendarBookingsScreenState extends ConsumerState<CalendarBookingsScreen> {
  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();
  String _searchPhone = '';
  final Set<String> _dispatchingBookingIds = {};

  bool _isSameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _bookingCoversDay(BookingModel b, DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    final start = DateTime(b.startDate.year, b.startDate.month, b.startDate.day);
    final end = DateTime(b.endDate.year, b.endDate.month, b.endDate.day);
    return !d.isBefore(start) && !d.isAfter(end);
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'booked':
        return AppTheme.primarySaffron;
      case 'dispatched':
        return Colors.blue.shade700;
      case 'returned':
        return Colors.purple.shade700;
      case 'completed':
        return AppTheme.successGreen;
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider);
    final t = (String k) => AppLocalizations.tr(lang, k);
    final bookingsAsync = ref.watch(bookingsProvider);
    final selectedDayOnly = DateTime(_selectedDay.year, _selectedDay.month, _selectedDay.day);
    final availabilityAsync = ref.watch(
      availabilityProvider(DateRangeQuery(selectedDayOnly, selectedDayOnly)),
    );

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primarySaffron,
        foregroundColor: Colors.white,
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CreateBookingScreen(initialStartDate: _selectedDay),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: Text(t('new_booking')),
      ),
      body: bookingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error: $err')),
        data: (allBookings) {
          final dayBookings = allBookings.where((b) {
            final matchesDate = _bookingCoversDay(b, _selectedDay);
            final matchesSearch =
                _searchPhone.isEmpty || b.customerPhone.contains(_searchPhone);
            return matchesDate && matchesSearch;
          }).toList();

          return RefreshIndicator(
            onRefresh: () async {
              await ref.read(bookingsProvider.notifier).refresh();
              ref.invalidate(availabilityProvider(DateRangeQuery(selectedDayOnly, selectedDayOnly)));
            },
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search by customer phone...',
                    prefixIcon: Icon(Icons.search),
                  ),
                  keyboardType: TextInputType.phone,
                  onChanged: (val) => setState(() => _searchPhone = val.trim()),
                ),
                const SizedBox(height: 10),
                Card(
                  child: TableCalendar<BookingModel>(
                    firstDay: DateTime.utc(2024, 1, 1),
                    lastDay: DateTime.utc(2030, 12, 31),
                    focusedDay: _focusedDay,
                    selectedDayPredicate: (day) => _isSameDate(day, _selectedDay),
                    eventLoader: (day) => allBookings
                        .where((b) =>
                            b.status != 'cancelled' && _bookingCoversDay(b, day))
                        .toList(),
                    calendarStyle: const CalendarStyle(
                      todayDecoration: BoxDecoration(
                        color: AppTheme.deepMaroon,
                        shape: BoxShape.circle,
                      ),
                      selectedDecoration: BoxDecoration(
                        color: AppTheme.primarySaffron,
                        shape: BoxShape.circle,
                      ),
                      markerDecoration: BoxDecoration(
                        color: AppTheme.dangerRed,
                        shape: BoxShape.circle,
                      ),
                    ),
                    onDaySelected: (selected, focused) {
                      setState(() {
                        _selectedDay = selected;
                        _focusedDay = focused;
                      });
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Available Stock on ${DateFormat('dd MMM yyyy').format(_selectedDay)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.deepMaroon,
                  ),
                ),
                const SizedBox(height: 6),
                availabilityAsync.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (e, _) => Text('Error loading stock: $e'),
                  data: (items) => SizedBox(
                    height: 68,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final item = items[idx];
                        return Chip(
                          avatar: CircleAvatar(
                            backgroundColor: item.availableQuantity > 0
                                ? AppTheme.successGreen
                                : AppTheme.dangerRed,
                            child: Text(
                              '${item.availableQuantity}',
                              style: const TextStyle(fontSize: 11, color: Colors.white),
                            ),
                          ),
                          label: Text('${item.displayName(lang)} / ${item.totalQuantity}'),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${t('bookings')} (${dayBookings.length})',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.deepMaroon,
                  ),
                ),
                const SizedBox(height: 8),
                if (dayBookings.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(t('no_records')),
                    ),
                  )
                else
                  ...dayBookings.map(
                    (b) => Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${b.customerName} (+91 ${b.customerPhone})',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _statusColor(b.status).withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    b.status.toUpperCase(),
                                    style: TextStyle(
                                      color: _statusColor(b.status),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${DateFormat('dd MMM').format(b.startDate)} - ${DateFormat('dd MMM yyyy').format(b.endDate)} • ${b.eventAddress}',
                              style: const TextStyle(color: AppTheme.textMuted, fontSize: 12),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${t('total_amount')}: ₹${(b.totalAmount + b.damageCharges).toStringAsFixed(0)}  |  ${t('balance_due')}: ₹${b.balanceAmount.toStringAsFixed(0)}',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                OutlinedButton.icon(
                                  icon: const Icon(Icons.picture_as_pdf, size: 18),
                                  label: Text(t('whatsapp_bill')),
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => BillPreviewScreen(booking: b),
                                      ),
                                    );
                                  },
                                ),
                                if (b.status == 'booked' || b.status == 'dispatched')
                                  OutlinedButton.icon(
                                    icon: const Icon(Icons.edit_note, size: 18),
                                    label: Text(t('edit_items')),
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              EditBookingItemsScreen(booking: b),
                                        ),
                                      );
                                    },
                                  ),
                                if (b.status == 'booked')
                                  FilledButton.icon(
                                    icon: _dispatchingBookingIds.contains(b.id)
                                        ? AppFeedback.spinner(size: 16)
                                        : const Icon(Icons.local_shipping, size: 18),
                                    label: Text(t('dispatch_now')),
                                    onPressed: _dispatchingBookingIds.contains(b.id)
                                        ? null
                                        : () async {
                                            setState(() => _dispatchingBookingIds.add(b.id));
                                            try {
                                              await ref
                                                  .read(bookingsProvider.notifier)
                                                  .dispatchBooking(b.id);
                                              if (mounted) {
                                                AppFeedback.showSuccess(
                                                  this.context,
                                                  lang == 'hi'
                                                      ? 'सामान डिस्पैच हो गया!'
                                                      : 'Booking marked as Dispatched!',
                                                );
                                              }
                                            } catch (e) {
                                              if (mounted) {
                                                AppFeedback.showError(
                                                  this.context,
                                                  e.toString(),
                                                );
                                              }
                                            } finally {
                                              if (mounted) {
                                                setState(
                                                    () => _dispatchingBookingIds.remove(b.id));
                                              }
                                            }
                                          },
                                  ),
                                if (b.status == 'booked' || b.status == 'dispatched')
                                  FilledButton.tonalIcon(
                                    icon: const Icon(Icons.assignment_return, size: 18),
                                    label: Text(t('return_check')),
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => ReturnDamageScreen(booking: b),
                                        ),
                                      );
                                    },
                                  ),
                                if (b.balanceAmount > 0 && b.status != 'cancelled')
                                  OutlinedButton.icon(
                                    icon: const Icon(Icons.payments_outlined, size: 18),
                                    label: Text(t('record_payment')),
                                    onPressed: () => _showPaymentDialog(context, b),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 70),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showPaymentDialog(BuildContext context, BookingModel booking) async {
    final lang = ref.read(localeProvider);
    final amountCtrl = TextEditingController(
      text: booking.balanceAmount.toStringAsFixed(0),
    );
    String mode = 'UPI';
    bool isSaving = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) => AlertDialog(
          title: Text(lang == 'hi' ? 'पेमेंट दर्ज करें' : 'Record Payment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: amountCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: 'Amount (Max ₹${booking.balanceAmount.toStringAsFixed(0)})',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: mode,
                items: const [
                  DropdownMenuItem(value: 'Cash', child: Text('Cash')),
                  DropdownMenuItem(value: 'UPI', child: Text('UPI')),
                  DropdownMenuItem(value: 'Bank', child: Text('Bank Transfer')),
                ],
                onChanged: (v) => setStateDialog(() => mode = v ?? 'UPI'),
                decoration: const InputDecoration(labelText: 'Payment Mode'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.of(ctx).pop(),
              child: Text(AppLocalizations.tr(lang, 'cancel')),
            ),
            FilledButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      final amount = double.tryParse(amountCtrl.text.trim()) ?? 0;
                      if (amount <= 0) return;
                      setStateDialog(() => isSaving = true);
                      try {
                        await ref.read(bookingsProvider.notifier).recordPayment(
                              bookingId: booking.id,
                              amount: amount,
                              paymentMode: mode,
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        if (mounted) {
                          AppFeedback.showSuccess(
                            this.context,
                            lang == 'hi'
                                ? '₹${amount.toStringAsFixed(0)} पेमेंट दर्ज हो गया!'
                                : 'Payment of ₹${amount.toStringAsFixed(0)} recorded!',
                          );
                        }
                      } catch (e) {
                        if (mounted) {
                          AppFeedback.showError(this.context, e.toString());
                        }
                      } finally {
                        if (ctx.mounted) setStateDialog(() => isSaving = false);
                      }
                    },
              child: isSaving
                  ? AppFeedback.spinner(size: 16)
                  : Text(AppLocalizations.tr(lang, 'save')),
            ),
          ],
        ),
      ),
    );
  }
}
