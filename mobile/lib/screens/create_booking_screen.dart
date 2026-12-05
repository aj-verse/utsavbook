import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../core/localization/app_localizations.dart';
import '../core/theme/app_theme.dart';
import '../models/inventory_item.dart';
import '../providers/app_providers.dart';
import '../providers/booking_provider.dart';
import '../providers/inventory_provider.dart';
import '../widgets/quantity_input.dart';
import 'bill_preview_screen.dart';

class CreateBookingScreen extends ConsumerStatefulWidget {
  final DateTime? initialStartDate;

  const CreateBookingScreen({super.key, this.initialStartDate});

  @override
  ConsumerState<CreateBookingScreen> createState() => _CreateBookingScreenState();
}

class _CreateBookingScreenState extends ConsumerState<CreateBookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _advanceCtrl = TextEditingController(text: '0');

  late DateTime _startDate;
  late DateTime _endDate;
  String _paymentMode = 'Cash';
  final Map<String, int> _selectedQty = {};
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final base = widget.initialStartDate ?? DateTime.now();
    _startDate = DateTime(base.year, base.month, base.day);
    _endDate = _startDate;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _advanceCtrl.dispose();
    super.dispose();
  }

  int get _daysCount => _endDate.difference(_startDate).inDays + 1;

  double _computeEstimatedTotal(List<InventoryAvailabilityModel> items) {
    double total = 0;
    for (final item in items) {
      final qty = _selectedQty[item.itemId] ?? 0;
      if (qty > 0) {
        total += qty * item.defaultRatePerDay * _daysCount;
      }
    }
    return total;
  }

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
      initialDateRange: DateTimeRange(start: _startDate, end: _endDate),
    );
    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
        _selectedQty.clear();
      });
    }
  }

  Future<void> _saveBooking(List<InventoryAvailabilityModel> items) async {
    if (!_formKey.currentState!.validate()) return;
    final chosen = _selectedQty.entries
        .where((e) => e.value > 0)
        .map((e) => {'item_id': e.key, 'booked_qty': e.value})
        .toList();

    if (chosen.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least 1 rental item.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final created = await ref.read(bookingsProvider.notifier).createBooking(
            customerName: _nameCtrl.text.trim(),
            customerPhone: _phoneCtrl.text.trim(),
            eventAddress: _addressCtrl.text.trim(),
            startDate: _startDate,
            endDate: _endDate,
            advancePaid: double.tryParse(_advanceCtrl.text.trim()) ?? 0.0,
            paymentMode: _paymentMode,
            items: chosen,
          );
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => BillPreviewScreen(booking: created),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.dangerRed),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider);
    final t = (String k) => AppLocalizations.tr(lang, k);
    final availAsync = ref.watch(
      availabilityProvider(DateRangeQuery(_startDate, _endDate)),
    );

    return Scaffold(
      appBar: AppBar(title: Text(t('new_booking'))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              t('customer_details'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _nameCtrl,
              decoration: InputDecoration(labelText: t('customer_name')),
              validator: (v) => (v == null || v.trim().length < 2) ? 'Required' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: t('customer_phone'), prefixText: '+91 '),
              validator: (v) =>
                  (v == null || v.trim().length < 10) ? 'Valid 10-digit phone' : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _addressCtrl,
              maxLines: 2,
              decoration: InputDecoration(labelText: t('event_address')),
              validator: (v) => (v == null || v.trim().length < 3) ? 'Required' : null,
            ),
            const SizedBox(height: 16),
            Text(
              t('event_dates'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Card(
              child: ListTile(
                leading: const Icon(Icons.date_range, color: AppTheme.primarySaffron),
                title: Text(
                  '${DateFormat('dd MMM yyyy').format(_startDate)}  →  ${DateFormat('dd MMM yyyy').format(_endDate)}',
                ),
                subtitle: Text('$_daysCount day(s) rental'),
                trailing: TextButton(onPressed: _pickDateRange, child: const Text('Change')),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              t('select_items'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            availAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Text('Error: $err'),
              data: (items) {
                final estimatedTotal = _computeEstimatedTotal(items);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...items.map((item) {
                      final qty = _selectedQty[item.itemId] ?? 0;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                                      '${t('available')}: ${item.availableQuantity}  •  ₹${item.defaultRatePerDay.toStringAsFixed(0)}/day',
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: item.availableQuantity > 0
                                            ? AppTheme.successGreen
                                            : AppTheme.dangerRed,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              QuantityInput(
                                key: ValueKey('${item.itemId}_${_startDate.toIso8601String()}_${_endDate.toIso8601String()}'),
                                value: qty,
                                maxValue: item.availableQuantity,
                                onChanged: (next) {
                                  setState(() => _selectedQty[item.itemId] = next);
                                },
                                onMaxExceeded: () {
                                  ScaffoldMessenger.of(context)
                                    ..hideCurrentSnackBar()
                                    ..showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          lang == 'hi'
                                              ? '${item.displayName(lang)}: अधिकतम उपलब्ध संख्या ${item.availableQuantity} है।'
                                              : '${item.displayName(lang)}: Maximum available quantity is ${item.availableQuantity}.',
                                        ),
                                        backgroundColor: AppTheme.warningAmber,
                                        duration: const Duration(seconds: 2),
                                      ),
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
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(t('total_amount'),
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold)),
                            Text(
                              '₹${estimatedTotal.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.deepMaroon,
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
                          child: TextFormField(
                            controller: _advanceCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(labelText: t('advance_paid')),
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
                      onPressed: _isSaving ? null : () => _saveBooking(items),
                      child: _isSaving
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Text(t('save_booking')),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
