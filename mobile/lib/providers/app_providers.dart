import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/network/dio_client.dart';
import '../core/storage/local_storage.dart';
import '../services/api_service.dart';

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden in main()');
});

final localStorageProvider = Provider<LocalStorageService>((ref) {
  return LocalStorageService(ref.watch(sharedPreferencesProvider));
});

/// Global flag flipped to true whenever backend returns HTTP 402 SUBSCRIPTION_EXPIRED
final subscriptionPaywallTriggerProvider = StateProvider<bool>((ref) => false);

final dioClientProvider = Provider<DioClient>((ref) {
  final storage = ref.watch(localStorageProvider);
  return DioClient(
    storage: storage,
    onSubscriptionExpired: () {
      ref.read(subscriptionPaywallTriggerProvider.notifier).state = true;
    },
  );
});

final apiServiceProvider = Provider<ApiService>((ref) {
  return ApiService(ref.watch(dioClientProvider));
});

class LocaleNotifier extends Notifier<String> {
  @override
  String build() {
    return ref.read(localStorageProvider).language;
  }

  Future<void> toggleLanguage() async {
    final next = state == 'en' ? 'hi' : 'en';
    await setLanguage(next);
  }

  Future<void> setLanguage(String langCode) async {
    state = langCode;
    await ref.read(localStorageProvider).saveLanguage(langCode);
    final token = ref.read(localStorageProvider).accessToken;
    if (token != null && token.isNotEmpty) {
      try {
        await ref.read(apiServiceProvider).updateLanguage(langCode);
      } catch (_) {
        // Offline/non-blocking preference sync
      }
    }
  }
}

final localeProvider = NotifierProvider<LocaleNotifier, String>(LocaleNotifier.new);
