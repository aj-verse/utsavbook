double _parseDouble(dynamic value) {
  if (value == null) return 0.0;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? 0.0;
}

class InventoryItemModel {
  final String id;
  final String vendorId;
  final String itemName;
  final String? itemNameHi;
  final String category;
  final int totalQuantity;
  final double defaultRatePerDay;
  final double damageChargePerUnit;
  final bool isActive;

  const InventoryItemModel({
    required this.id,
    required this.vendorId,
    required this.itemName,
    this.itemNameHi,
    required this.category,
    required this.totalQuantity,
    required this.defaultRatePerDay,
    required this.damageChargePerUnit,
    required this.isActive,
  });

  String displayName(String langCode) {
    if (langCode == 'hi' && itemNameHi != null && itemNameHi!.trim().isNotEmpty) {
      return itemNameHi!;
    }
    return itemName;
  }

  factory InventoryItemModel.fromJson(Map<String, dynamic> json) {
    return InventoryItemModel(
      id: json['id'].toString(),
      vendorId: json['vendor_id'].toString(),
      itemName: json['item_name'] as String,
      itemNameHi: json['item_name_hi'] as String?,
      category: json['category'] as String,
      totalQuantity: (json['total_quantity'] as num).toInt(),
      defaultRatePerDay: _parseDouble(json['default_rate_per_day']),
      damageChargePerUnit: _parseDouble(json['damage_charge_per_unit']),
      isActive: json['is_active'] as bool? ?? true,
    );
  }
}

class InventoryAvailabilityModel {
  final String itemId;
  final String itemName;
  final String? itemNameHi;
  final String category;
  final int totalQuantity;
  final int bookedQuantity;
  final int availableQuantity;
  final double defaultRatePerDay;
  final double damageChargePerUnit;

  const InventoryAvailabilityModel({
    required this.itemId,
    required this.itemName,
    this.itemNameHi,
    required this.category,
    required this.totalQuantity,
    required this.bookedQuantity,
    required this.availableQuantity,
    required this.defaultRatePerDay,
    required this.damageChargePerUnit,
  });

  String displayName(String langCode) {
    if (langCode == 'hi' && itemNameHi != null && itemNameHi!.trim().isNotEmpty) {
      return itemNameHi!;
    }
    return itemName;
  }

  factory InventoryAvailabilityModel.fromJson(Map<String, dynamic> json) {
    return InventoryAvailabilityModel(
      itemId: json['item_id'].toString(),
      itemName: json['item_name'] as String,
      itemNameHi: json['item_name_hi'] as String?,
      category: json['category'] as String,
      totalQuantity: (json['total_quantity'] as num).toInt(),
      bookedQuantity: (json['booked_quantity'] as num).toInt(),
      availableQuantity: (json['available_quantity'] as num).toInt(),
      defaultRatePerDay: _parseDouble(json['default_rate_per_day']),
      damageChargePerUnit: _parseDouble(json['damage_charge_per_unit']),
    );
  }
}
