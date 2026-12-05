import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/localization/app_localizations.dart';
import '../core/theme/app_theme.dart';
import '../models/booking.dart';
import '../providers/app_providers.dart';
import '../providers/booking_provider.dart';
import '../providers/subscription_provider.dart';
import '../widgets/app_feedback.dart';
import 'bill_preview_screen.dart';
import 'create_booking_screen.dart';
import 'edit_booking_items_screen.dart';
import 'paywall_screen.dart';
import 'return_damage_screen.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider);
    final t = (String k) => AppLocalizations.tr(lang, k);
    final summaryAsync = ref.watch(dashboardSummaryProvider);
    final subAsync = ref.watch(subscriptionProvider);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(dashboardSummaryProvider);
        await ref.read(subscriptionProvider.notifier).refresh();
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (subAsync.valueOrNull != null &&
              subAsync.valueOrNull!.planType == 'trial') ...[
            Card(
              color: AppTheme.warmCream,
              child: ListTile(
                leading: const Icon(Icons.timer, color: AppTheme.primarySaffron),
                title: Text(
                  '${t('trial_banner')} (${subAsync.valueOrNull!.daysRemaining} ${t('days_left')})',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                trailing: TextButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const PaywallScreen()),
                    );
                  },
                  child: Text(t('renew_now')),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          summaryAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (err, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text('Error: $err'),
              ),
            ),
            data: (summary) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _MetricCard(
                        title: t('today_dispatches'),
                        value: '${summary.todayDispatchesCount}',
                        icon: Icons.local_shipping,
                        color: AppTheme.primarySaffron,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MetricCard(
                        title: t('today_returns'),
                        value: '${summary.todayReturnsCount}',
                        icon: Icons.assignment_return,
                        color: AppTheme.deepMaroon,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _MetricCard(
                  title: t('pending_balance'),
                  value: '₹${summary.pendingBalanceTotal.toStringAsFixed(0)}',
                  icon: Icons.account_balance_wallet,
                  color: AppTheme.dangerRed,
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const CreateBookingScreen()),
                    );
                  },
                  icon: const Icon(Icons.add_circle_outline),
                  label: Text(t('new_booking')),
                ),
                const SizedBox(height: 20),
                _SectionHeader(title: t('today_dispatches')),
                const SizedBox(height: 8),
                if (summary.todayDispatches.isEmpty)
                  _EmptyBox(text: t('no_records'))
                else
                  ...summary.todayDispatches.map(
                    (b) => _DashboardBookingTile(
                      booking: b,
                      isReturnAction: false,
                    ),
                  ),
                const SizedBox(height: 16),
                _SectionHeader(title: t('today_returns')),
                const SizedBox(height: 8),
                if (summary.todayReturns.isEmpty)
                  _EmptyBox(text: t('no_records'))
                else
                  ...summary.todayReturns.map(
                    (b) => _DashboardBookingTile(
                      booking: b,
                      isReturnAction: true,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 12, color: AppTheme.textMuted)),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        color: AppTheme.deepMaroon,
      ),
    );
  }
}

class _EmptyBox extends StatelessWidget {
  final String text;
  const _EmptyBox({required this.text});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(text, style: const TextStyle(color: AppTheme.textMuted)),
      ),
    );
  }
}

class _DashboardBookingTile extends ConsumerStatefulWidget {
  final BookingModel booking;
  final bool isReturnAction;

  const _DashboardBookingTile({
    required this.booking,
    required this.isReturnAction,
  });

  @override
  ConsumerState<_DashboardBookingTile> createState() =>
      _DashboardBookingTileState();
}

class _DashboardBookingTileState extends ConsumerState<_DashboardBookingTile> {
  bool _isDispatching = false;

  Future<void> _handleDispatch() async {
    final lang = ref.read(localeProvider);
    setState(() => _isDispatching = true);
    try {
      await ref
          .read(bookingsProvider.notifier)
          .dispatchBooking(widget.booking.id);
      if (mounted) {
        AppFeedback.showSuccess(
          context,
          lang == 'hi'
              ? '${widget.booking.customerName} की बुकिंग डिस्पैच हो गई!'
              : '${widget.booking.customerName}\'s booking marked as Dispatched!',
        );
      }
    } catch (e) {
      if (mounted) AppFeedback.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _isDispatching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider);
    final t = (String k) => AppLocalizations.tr(lang, k);
    final booking = widget.booking;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        title: Text(
          booking.customerName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          '${booking.eventAddress}\n${t('balance_due')}: ₹${booking.balanceAmount.toStringAsFixed(0)}',
        ),
        isThreeLine: true,
        trailing: Wrap(
          spacing: 6,
          children: [
            IconButton(
              tooltip: t('edit_items'),
              icon: const Icon(Icons.edit_note, color: AppTheme.deepMaroon),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => EditBookingItemsScreen(booking: booking),
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.receipt_long, color: AppTheme.primarySaffron),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => BillPreviewScreen(booking: booking),
                  ),
                );
              },
            ),
            if (widget.isReturnAction)
              FilledButton(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ReturnDamageScreen(booking: booking),
                    ),
                  );
                },
                child: const Text('Return'),
              )
            else if (booking.status == 'booked')
              FilledButton(
                onPressed: _isDispatching ? null : _handleDispatch,
                child: _isDispatching
                    ? AppFeedback.spinner(size: 16)
                    : const Text('Dispatch'),
              ),
          ],
        ),
      ),
    );
  }
}
