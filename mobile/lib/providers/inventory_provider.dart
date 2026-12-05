import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/inventory_item.dart';
import 'app_providers.dart';

class DateRangeQuery {
  final DateTime startDate;
  final DateTime endDate;

  const DateRangeQuery(this.startDate, this.endDate);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DateRangeQuery &&
          startDate.year == other.startDate.year &&
          startDate.month == other.startDate.month &&
          startDate.day == other.startDate.day &&
          endDate.year == other.endDate.year &&
          endDate.month == other.endDate.month &&
          endDate.day == other.endDate.day;

  @override
  int get hashCode => Object.hash(
        startDate.year,
        startDate.month,
        startDate.day,
        endDate.year,
        endDate.month,
        endDate.day,
      );
}

class InventoryNotifier extends AsyncNotifier<List<InventoryItemModel>> {
  @override
  Future<List<InventoryItemModel>> build() async {
    return ref.read(apiServiceProvider).getInventory(includeInactive: true);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(apiServiceProvider).getInventory(includeInactive: true),
    );
  }

  Future<void> addItem({
    required String itemName,
    String? itemNameHi,
    required String category,
    required int totalQuantity,
    required double defaultRatePerDay,
    required double damageChargePerUnit,
  }) async {
    await ref.read(apiServiceProvider).createInventoryItem(
          itemName: itemName,
          itemNameHi: itemNameHi,
          category: category,
          totalQuantity: totalQuantity,
          defaultRatePerDay: defaultRatePerDay,
          damageChargePerUnit: damageChargePerUnit,
        );
    await refresh();
  }

  Future<void> updateItem({
    required String itemId,
    required String itemName,
    String? itemNameHi,
    required String category,
    required int totalQuantity,
    required double defaultRatePerDay,
    required double damageChargePerUnit,
  }) async {
    await ref.read(apiServiceProvider).updateInventoryItem(
          itemId: itemId,
          itemName: itemName,
          itemNameHi: itemNameHi,
          category: category,
          totalQuantity: totalQuantity,
          defaultRatePerDay: defaultRatePerDay,
          damageChargePerUnit: damageChargePerUnit,
        );
    await refresh();
  }

  Future<void> setItemActive(String itemId, bool isActive) async {
    await ref.read(apiServiceProvider).setInventoryItemActive(
          itemId: itemId,
          isActive: isActive,
        );
    await refresh();
  }

  Future<void> deleteItem(String itemId) async {
    await ref.read(apiServiceProvider).deleteInventoryItem(itemId);
    await refresh();
  }
}

final inventoryProvider =
    AsyncNotifierProvider<InventoryNotifier, List<InventoryItemModel>>(
  InventoryNotifier.new,
);

final availabilityProvider = FutureProvider.autoDispose
    .family<List<InventoryAvailabilityModel>, DateRangeQuery>((ref, range) {
  return ref.read(apiServiceProvider).getAvailability(
        startDate: range.startDate,
        endDate: range.endDate,
      );
});
