import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/booking.dart';
import 'app_providers.dart';

final dashboardSummaryProvider = FutureProvider.autoDispose<DashboardSummaryModel>((ref) {
  return ref.read(apiServiceProvider).getDashboardSummary();
});

class BookingsNotifier extends AsyncNotifier<List<BookingModel>> {
  @override
  Future<List<BookingModel>> build() async {
    return ref.read(apiServiceProvider).getBookings();
  }

  Future<void> refresh({String? status, String? phone, DateTime? date}) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(apiServiceProvider).getBookings(
            status: status,
            customerPhone: phone,
            date: date,
          ),
    );
  }

  Future<BookingModel> createBooking({
    required String customerName,
    required String customerPhone,
    required String eventAddress,
    required DateTime startDate,
    required DateTime endDate,
    required double advancePaid,
    required String paymentMode,
    String? notes,
    required List<Map<String, dynamic>> items,
  }) async {
    final created = await ref.read(apiServiceProvider).createBooking(
          customerName: customerName,
          customerPhone: customerPhone,
          eventAddress: eventAddress,
          startDate: startDate,
          endDate: endDate,
          advancePaid: advancePaid,
          paymentMode: paymentMode,
          notes: notes,
          items: items,
        );
    await refresh();
    ref.invalidate(dashboardSummaryProvider);
    return created;
  }

  Future<BookingModel> updateBookingItems({
    required String bookingId,
    required List<Map<String, dynamic>> items,
    String? notes,
  }) async {
    final updated = await ref.read(apiServiceProvider).updateBookingItems(
          bookingId: bookingId,
          items: items,
          notes: notes,
        );
    await refresh();
    ref.invalidate(dashboardSummaryProvider);
    return updated;
  }

  Future<BookingModel> dispatchBooking(String bookingId) async {
    final updated = await ref.read(apiServiceProvider).dispatchBooking(bookingId);
    await refresh();
    ref.invalidate(dashboardSummaryProvider);
    return updated;
  }

  Future<BookingModel> returnBooking({
    required String bookingId,
    required List<Map<String, dynamic>> items,
    double extraPaymentAmount = 0.0,
    String paymentMode = 'Cash',
    String? notes,
  }) async {
    final updated = await ref.read(apiServiceProvider).returnBooking(
          bookingId: bookingId,
          items: items,
          extraPaymentAmount: extraPaymentAmount,
          paymentMode: paymentMode,
          notes: notes,
        );
    await refresh();
    ref.invalidate(dashboardSummaryProvider);
    return updated;
  }

  Future<BookingModel> recordPayment({
    required String bookingId,
    required double amount,
    required String paymentMode,
    String? notes,
  }) async {
    final updated = await ref.read(apiServiceProvider).recordPayment(
          bookingId: bookingId,
          amount: amount,
          paymentMode: paymentMode,
          notes: notes,
        );
    await refresh();
    ref.invalidate(dashboardSummaryProvider);
    return updated;
  }
}

final bookingsProvider =
    AsyncNotifierProvider<BookingsNotifier, List<BookingModel>>(
  BookingsNotifier.new,
);
