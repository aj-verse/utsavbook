import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'providers/auth_provider.dart';
import 'screens/home_shell_screen.dart';
import 'screens/splash_auth_screen.dart';

class TentHouseSaaSApp extends ConsumerWidget {
  const TentHouseSaaSApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);

    return MaterialApp(
      title: 'UtsavBook',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: switch (authState.status) {
        AuthStatus.loading => const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
        AuthStatus.authenticated => const HomeShellScreen(),
        AuthStatus.unauthenticated => const SplashAuthScreen(),
      },
    );
  }
}
