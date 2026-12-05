import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/localization/app_localizations.dart';
import '../providers/app_providers.dart';
import '../providers/auth_provider.dart';
import 'calendar_bookings_screen.dart';
import 'dashboard_screen.dart';
import 'inventory_master_screen.dart';
import 'paywall_screen.dart';

class HomeShellScreen extends ConsumerStatefulWidget {
  const HomeShellScreen({super.key});

  @override
  ConsumerState<HomeShellScreen> createState() => _HomeShellScreenState();
}

class _HomeShellScreenState extends ConsumerState<HomeShellScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider);
    final t = (String k) => AppLocalizations.tr(lang, k);
    final vendor = ref.watch(authProvider).vendor;
    final paywallTriggered = ref.watch(subscriptionPaywallTriggerProvider);

    if (paywallTriggered) {
      return const PaywallScreen(allowBack: false);
    }

    const pages = [
      DashboardScreen(),
      CalendarBookingsScreen(),
      InventoryMasterScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(vendor?.businessName ?? t('app_title'), style: const TextStyle(fontSize: 17)),
            if (vendor != null)
              Text(
                '${vendor.ownerName} • ${vendor.city}',
                style: const TextStyle(fontSize: 11, color: Colors.white70),
              ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: () => ref.read(localeProvider.notifier).toggleLanguage(),
            icon: const Icon(Icons.translate, color: Colors.white, size: 18),
            label: Text(
              lang == 'en' ? 'हिंदी' : 'EN',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            tooltip: t('renew_now'),
            icon: const Icon(Icons.workspace_premium_outlined),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PaywallScreen()),
              );
            },
          ),
          IconButton(
            tooltip: t('logout'),
            icon: const Icon(Icons.logout),
            onPressed: () => ref.read(authProvider.notifier).logout(),
          ),
        ],
      ),
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.dashboard_outlined),
            selectedIcon: const Icon(Icons.dashboard),
            label: t('dashboard'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.calendar_month_outlined),
            selectedIcon: const Icon(Icons.calendar_month),
            label: t('calendar'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.inventory_2_outlined),
            selectedIcon: const Icon(Icons.inventory_2),
            label: t('inventory'),
          ),
        ],
      ),
    );
  }
}
