import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/localization/app_localizations.dart';
import '../core/theme/app_theme.dart';
import '../models/inventory_item.dart';
import '../providers/app_providers.dart';
import '../providers/inventory_provider.dart';
import '../widgets/app_feedback.dart';

class InventoryMasterScreen extends ConsumerStatefulWidget {
  const InventoryMasterScreen({super.key});

  @override
  ConsumerState<InventoryMasterScreen> createState() => _InventoryMasterScreenState();
}

class _InventoryMasterScreenState extends ConsumerState<InventoryMasterScreen> {
  static const _categories = ['All', 'Chair', 'Tent', 'Utensils', 'Lighting', 'Mattress'];
  String _selectedCategory = 'All';
  bool _showInactive = false;
  final Set<String> _busyItemIds = {};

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
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              scrollDirection: Axis.horizontal,
              children: [
                for (final cat in _categories) ...[
                  ChoiceChip(
                    label: Text(cat),
                    selected: _selectedCategory == cat,
                    onSelected: (_) => setState(() => _selectedCategory = cat),
                  ),
                  const SizedBox(width: 8),
                ],
                FilterChip(
                  label: Text(lang == 'hi' ? 'निष्क्रिय दिखाएं' : 'Show Inactive'),
                  selected: _showInactive,
                  onSelected: (v) => setState(() => _showInactive = v),
                ),
              ],
            ),
          ),
          Expanded(
            child: invAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('Error: $err')),
              data: (items) {
                final filtered = items.where((i) {
                  final catOk = _selectedCategory == 'All' || i.category == _selectedCategory;
                  final activeOk = _showInactive ? true : i.isActive;
                  return catOk && activeOk;
                }).toList();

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
                      final isBusy = _busyItemIds.contains(item.id);
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        color: item.isActive ? null : Colors.grey.shade100,
                        child: ListTile(
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.displayName(lang),
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: item.isActive ? null : AppTheme.textMuted,
                                    decoration:
                                        item.isActive ? null : TextDecoration.lineThrough,
                                  ),
                                ),
                              ),
                              if (!item.isActive)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade300,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    lang == 'hi' ? 'निष्क्रिय' : 'INACTIVE',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          subtitle: Text(
                            '${item.category} • Stock: ${item.totalQuantity} • ₹${item.defaultRatePerDay.toStringAsFixed(0)}/day • Dmg: ₹${item.damageChargePerUnit.toStringAsFixed(0)}',
                          ),
                          trailing: isBusy
                              ? Padding(
                                  padding: const EdgeInsets.all(8),
                                  child: AppFeedback.spinner(
                                    color: AppTheme.primarySaffron,
                                  ),
                                )
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: t('edit_item'),
                                      icon: const Icon(Icons.edit_outlined),
                                      onPressed: () =>
                                          _openItemModal(context, existing: item),
                                    ),
                                    if (item.isActive)
                                      IconButton(
                                        tooltip: lang == 'hi'
                                            ? 'हटाएं / निष्क्रिय करें'
                                            : 'Delete / Deactivate',
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: AppTheme.dangerRed,
                                        ),
                                        onPressed: () => _confirmDeactivate(item),
                                      )
                                    else
                                      IconButton(
                                        tooltip: lang == 'hi'
                                            ? 'पुनः सक्रिय करें'
                                            : 'Reactivate',
                                        icon: const Icon(
                                          Icons.restore,
                                          color: AppTheme.successGreen,
                                        ),
                                        onPressed: () => _reactivateItem(item),
                                      ),
                                  ],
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

  Future<void> _confirmDeactivate(InventoryItemModel item) async {
    final lang = ref.read(localeProvider);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(lang == 'hi' ? 'सामान निष्क्रिय करें?' : 'Deactivate Item?'),
        content: Text(
          lang == 'hi'
              ? '"${item.displayName(lang)}" को सक्रिय स्टॉक से हटाया जाएगा (पुरानी बुकिंग सुरक्षित रहेंगी)।'
              : '"${item.displayName(lang)}" will be deactivated and hidden from new bookings (past bookings remain safe).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(AppLocalizations.tr(lang, 'cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.dangerRed),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(lang == 'hi' ? 'हटाएं' : 'Deactivate'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;
    setState(() => _busyItemIds.add(item.id));
    try {
      await ref.read(inventoryProvider.notifier).deleteItem(item.id);
      if (mounted) {
        AppFeedback.showSuccess(
          context,
          lang == 'hi'
              ? '"${item.displayName(lang)}" निष्क्रिय कर दिया गया।'
              : '"${item.displayName(lang)}" deactivated successfully.',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _busyItemIds.remove(item.id));
    }
  }

  Future<void> _reactivateItem(InventoryItemModel item) async {
    final lang = ref.read(localeProvider);
    setState(() => _busyItemIds.add(item.id));
    try {
      await ref.read(inventoryProvider.notifier).setItemActive(item.id, true);
      if (mounted) {
        AppFeedback.showSuccess(
          context,
          lang == 'hi'
              ? '"${item.displayName(lang)}" पुनः सक्रिय हो गया!'
              : '"${item.displayName(lang)}" reactivated!',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _busyItemIds.remove(item.id));
    }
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
    bool isSaving = false;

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
                  onPressed: isSaving
                      ? null
                      : () async {
                          final name = nameCtrl.text.trim();
                          final qty = int.tryParse(qtyCtrl.text.trim()) ?? -1;
                          final rate = double.tryParse(rateCtrl.text.trim()) ?? -1;
                          final dmg = double.tryParse(dmgCtrl.text.trim()) ?? 0;
                          if (name.isEmpty || qty < 0 || rate < 0) {
                            AppFeedback.showWarning(
                              context,
                              lang == 'hi'
                                  ? 'कृपया सही नाम, मात्रा और किराया भरें।'
                                  : 'Please enter valid item name, quantity, and rate.',
                            );
                            return;
                          }

                          setStateModal(() => isSaving = true);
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
                            if (mounted) {
                              AppFeedback.showSuccess(
                                this.context,
                                existing == null
                                    ? (lang == 'hi'
                                        ? 'नया सामान जुड़ गया!'
                                        : 'Item added successfully!')
                                    : (lang == 'hi'
                                        ? 'सामान अपडेट हो गया!'
                                        : 'Item updated successfully!'),
                              );
                            }
                          } catch (e) {
                            if (mounted) AppFeedback.showError(this.context, e.toString());
                          } finally {
                            if (ctx.mounted) setStateModal(() => isSaving = false);
                          }
                        },
                  child: isSaving ? AppFeedback.spinner() : Text(t('save')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
