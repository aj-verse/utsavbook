import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/localization/app_localizations.dart';
import '../core/theme/app_theme.dart';
import '../models/inventory_item.dart';
import '../providers/app_providers.dart';
import '../providers/inventory_provider.dart';

class InventoryMasterScreen extends ConsumerStatefulWidget {
  const InventoryMasterScreen({super.key});

  @override
  ConsumerState<InventoryMasterScreen> createState() => _InventoryMasterScreenState();
}

class _InventoryMasterScreenState extends ConsumerState<InventoryMasterScreen> {
  static const _categories = ['All', 'Chair', 'Tent', 'Utensils', 'Lighting', 'Mattress'];
  String _selectedCategory = 'All';

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider);
    final t = (String k) => AppLocalizations.tr(lang, k);
    final invAsync = ref.watch(inventoryProvider);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppTheme.primarySaffron,
        foregroundColor: Colors.white,
        onPressed: () => _openItemModal(context),
        icon: const Icon(Icons.add),
        label: Text(t('add_item')),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 54,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, idx) {
                final cat = _categories[idx];
                return ChoiceChip(
                  label: Text(cat),
                  selected: _selectedCategory == cat,
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                );
              },
            ),
          ),
          Expanded(
            child: invAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
              data: (items) {
                final filtered = _selectedCategory == 'All'
                    ? items
                    : items.where((i) => i.category == _selectedCategory).toList();

                if (filtered.isEmpty) {
                  return Center(child: Text(t('no_records')));
                }

                return RefreshIndicator(
                  onRefresh: () => ref.read(inventoryProvider.notifier).refresh(),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 80),
                    itemCount: filtered.length,
                    itemBuilder: (_, idx) {
                      final item = filtered[idx];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(
                            item.displayName(lang),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${item.category} • Stock: ${item.totalQuantity} • ₹${item.defaultRatePerDay.toStringAsFixed(0)}/day • Dmg: ₹${item.damageChargePerUnit.toStringAsFixed(0)}',
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _openItemModal(context, existing: item),
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openItemModal(BuildContext context, {InventoryItemModel? existing}) async {
    final lang = ref.read(localeProvider);
    final t = (String k) => AppLocalizations.tr(lang, k);

    final nameCtrl = TextEditingController(text: existing?.itemName ?? '');
    final nameHiCtrl = TextEditingController(text: existing?.itemNameHi ?? '');
    final qtyCtrl = TextEditingController(text: existing?.totalQuantity.toString() ?? '');
    final rateCtrl =
        TextEditingController(text: existing?.defaultRatePerDay.toStringAsFixed(0) ?? '');
    final dmgCtrl =
        TextEditingController(text: existing?.damageChargePerUnit.toStringAsFixed(0) ?? '0');
    String category = existing?.category ?? 'Chair';

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateModal) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 16,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  existing == null ? t('add_item') : t('edit_item'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: t('item_name')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameHiCtrl,
                  decoration: InputDecoration(labelText: t('item_name_hi')),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  items: const ['Chair', 'Tent', 'Utensils', 'Lighting', 'Mattress']
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setStateModal(() => category = v ?? 'Chair'),
                  decoration: InputDecoration(labelText: t('category')),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: qtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: t('total_qty')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: rateCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: t('rate_per_day')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: dmgCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: t('damage_charge')),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    final qty = int.tryParse(qtyCtrl.text.trim()) ?? -1;
                    final rate = double.tryParse(rateCtrl.text.trim()) ?? -1;
                    final dmg = double.tryParse(dmgCtrl.text.trim()) ?? 0;
                    if (name.isEmpty || qty < 0 || rate < 0) return;

                    try {
                      if (existing == null) {
                        await ref.read(inventoryProvider.notifier).addItem(
                              itemName: name,
                              itemNameHi: nameHiCtrl.text.trim(),
                              category: category,
                              totalQuantity: qty,
                              defaultRatePerDay: rate,
                              damageChargePerUnit: dmg,
                            );
                      } else {
                        await ref.read(inventoryProvider.notifier).updateItem(
                              itemId: existing.id,
                              itemName: name,
                              itemNameHi: nameHiCtrl.text.trim(),
                              category: category,
                              totalQuantity: qty,
                              defaultRatePerDay: rate,
                              damageChargePerUnit: dmg,
                            );
                      }
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    } catch (e) {
                      if (ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.dangerRed),
                        );
                      }
                    }
                  },
                  child: Text(t('save')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
