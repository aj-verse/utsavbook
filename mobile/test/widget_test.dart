import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:tenthouse_saas/app.dart';
import 'package:tenthouse_saas/core/localization/app_localizations.dart';
import 'package:tenthouse_saas/models/booking.dart';
import 'package:tenthouse_saas/models/inventory_item.dart';
import 'package:tenthouse_saas/models/vendor.dart';
import 'package:tenthouse_saas/providers/app_providers.dart';
import 'package:tenthouse_saas/providers/inventory_provider.dart';
import 'package:tenthouse_saas/screens/inventory_master_screen.dart';
import 'package:tenthouse_saas/services/pdf_invoice_service.dart';
import 'package:tenthouse_saas/widgets/quantity_input.dart';

void main() {
  test('Localization supports English and Hindi toggle', () {
    expect(AppLocalizations.tr('en', 'new_booking'), '+ New Booking');
    expect(AppLocalizations.tr('hi', 'new_booking'), '+ नई बुकिंग');
  });

  test('Models parse FastAPI JSON decimal strings and nested lists', () {
    final avail = InventoryAvailabilityModel.fromJson({
      'item_id': '11111111-1111-1111-1111-111111111111',
      'item_name': 'Plastic Chair',
      'item_name_hi': 'प्लास्टिक कुर्सी',
      'category': 'Chair',
      'total_quantity': 100,
      'booked_quantity': 40,
      'available_quantity': 60,
      'default_rate_per_day': '15.00',
      'damage_charge_per_unit': '250.00',
    });
    expect(avail.availableQuantity, 60);
    expect(avail.defaultRatePerDay, 15.0);
    expect(avail.displayName('hi'), 'प्लास्टिक कुर्सी');

    final booking = BookingModel.fromJson({
      'id': '22222222-2222-2222-2222-222222222222',
      'vendor_id': '33333333-3333-3333-3333-333333333333',
      'customer_name': 'Amit Verma',
      'customer_phone': '9988776655',
      'event_address': 'Jaipur',
      'start_date': '2026-12-10',
      'end_date': '2026-12-12',
      'days_count': 3,
      'total_amount': '3150.00',
      'damage_charges': '0.00',
      'advance_paid': '1000.00',
      'balance_amount': '2150.00',
      'status': 'booked',
      'items': [],
      'payments': [],
    });
    expect(booking.daysCount, 3);
    expect(booking.balanceAmount, 2150.0);
  });

  test('PDF Invoice Service builds valid PDF bytes with UPI details', () async {
    const vendor = VendorModel(
      id: 'v1',
      businessName: 'Shree Ganesh Tent House',
      ownerName: 'Ramesh Sharma',
      phone: '8840870018',
      city: 'Jaipur',
      upiId: 'ganeshtent@upi',
      languagePref: 'en',
      isActive: true,
    );
    final booking = BookingModel(
      id: '12345678-1111-1111-1111-111111111111',
      vendorId: 'v1',
      customerName: 'Amit Verma',
      customerPhone: '9988776655',
      eventAddress: 'Malviya Nagar, Jaipur',
      startDate: DateTime(2026, 12, 10),
      endDate: DateTime(2026, 12, 11),
      daysCount: 2,
      totalAmount: 3000,
      damageCharges: 0,
      advancePaid: 1000,
      balanceAmount: 2000,
      status: 'booked',
      items: const [
        BookingItemModel(
          id: 'bi1',
          bookingId: '12345678-1111-1111-1111-111111111111',
          itemId: 'i1',
          itemName: 'Plastic Chair',
          bookedQty: 100,
          returnedQty: 0,
          damagedQty: 0,
          rateApplied: 15,
          damageChargeApplied: 250,
        ),
      ],
      payments: const [],
    );

    final bytes = await PdfInvoiceService.buildBookingPdfBytes(
      vendor: vendor,
      booking: booking,
    );
    expect(bytes.length, greaterThan(500));
    expect(String.fromCharCodes(bytes.take(4)), '%PDF');
  });

  testWidgets('SplashAuthScreen renders and toggles Hindi/English language', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const TentHouseSaaSApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('UtsavBook'), findsWidgets);
    expect(find.text('हिंदी'), findsOneWidget);

    await tester.tap(find.text('हिंदी'));
    await tester.pumpAndSettle();

    expect(find.text('उत्सवबुक'), findsWidgets);
    expect(find.text('EN'), findsOneWidget);
  });

  testWidgets('QuantityInput supports direct typing, clamping, and +/- buttons',
      (tester) async {
    int currentValue = 0;
    bool maxExceededCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => QuantityInput(
              value: currentValue,
              maxValue: 400,
              onChanged: (next) => setState(() => currentValue = next),
              onMaxExceeded: () => maxExceededCalled = true,
            ),
          ),
        ),
      ),
    );

    // Type 250 directly
    await tester.enterText(find.byType(TextField), '250');
    await tester.pump();
    expect(currentValue, 250);
    expect(maxExceededCalled, isFalse);

    // Tap + button -> 251
    await tester.tap(find.byIcon(Icons.add_circle_outline));
    await tester.pump();
    expect(currentValue, 251);

    // Typing above max (500) clamps to 400 and triggers onMaxExceeded
    await tester.enterText(find.byType(TextField), '500');
    await tester.pump();
    expect(currentValue, 400);
    expect(maxExceededCalled, isTrue);
  });

  testWidgets('InventoryMasterScreen shows delete/inactivate action and confirmation',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          inventoryProvider.overrideWith(() => _FakeInventoryNotifier()),
        ],
        child: const MaterialApp(home: InventoryMasterScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Plastic Chair'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline));
    await tester.pumpAndSettle();

    expect(find.text('Deactivate Item?'), findsOneWidget);
  });
}

class _FakeInventoryNotifier extends InventoryNotifier {
  @override
  Future<List<InventoryItemModel>> build() async => const [
        InventoryItemModel(
          id: 'item-1',
          vendorId: 'v1',
          itemName: 'Plastic Chair',
          category: 'Chair',
          totalQuantity: 100,
          defaultRatePerDay: 15,
          damageChargePerUnit: 250,
          isActive: true,
        ),
      ];
}
