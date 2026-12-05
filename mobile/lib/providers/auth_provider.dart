import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/vendor.dart';
import 'app_providers.dart';
import 'subscription_provider.dart';

enum AuthStatus { loading, authenticated, unauthenticated }

class AuthState {
  final AuthStatus status;
  final VendorModel? vendor;
  final String? errorMessage;

  const AuthState({
    required this.status,
    this.vendor,
    this.errorMessage,
  });

  factory AuthState.loading() => const AuthState(status: AuthStatus.loading);
  factory AuthState.unauthenticated([String? error]) =>
      AuthState(status: AuthStatus.unauthenticated, errorMessage: error);
  factory AuthState.authenticated(VendorModel vendor) =>
      AuthState(status: AuthStatus.authenticated, vendor: vendor);
}

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future.microtask(_restoreSession);
    return AuthState.loading();
  }

  Future<void> _restoreSession() async {
    final storage = ref.read(localStorageProvider);
    final token = storage.accessToken;
    if (token == null || token.isEmpty) {
      state = AuthState.unauthenticated();
      return;
    }
    try {
      final vendor = await ref.read(apiServiceProvider).getMe();
      await storage.saveVendorJson(vendor.toJson());
      await ref.read(localeProvider.notifier).setLanguage(vendor.languagePref);
      state = AuthState.authenticated(vendor);
      await ref.read(subscriptionProvider.notifier).refresh();
    } catch (_) {
      final cached = storage.vendorJson;
      if (cached != null && storage.refreshToken != null) {
        state = AuthState.authenticated(VendorModel.fromJson(cached));
      } else {
        await storage.clearAuth();
        state = AuthState.unauthenticated();
      }
    }
  }

  Future<void> _handleAuthSuccess(AuthResultModel result) async {
    final storage = ref.read(localStorageProvider);
    await storage.saveTokens(
      accessToken: result.accessToken,
      refreshToken: result.refreshToken,
    );
    await storage.saveVendorJson(result.vendor.toJson());
    await ref.read(localeProvider.notifier).setLanguage(result.vendor.languagePref);
    state = AuthState.authenticated(result.vendor);
    await ref.read(subscriptionProvider.notifier).refresh();
  }

  Future<void> register({
    required String businessName,
    required String ownerName,
    required String phone,
    required String password,
    required String city,
    String? upiId,
  }) async {
    final lang = ref.read(localeProvider);
    final result = await ref.read(apiServiceProvider).register(
          businessName: businessName,
          ownerName: ownerName,
          phone: phone,
          password: password,
          city: city,
          upiId: upiId,
          languagePref: lang,
        );
    await _handleAuthSuccess(result);
  }

  Future<void> loginWithPassword({
    required String phone,
    required String password,
  }) async {
    final result = await ref.read(apiServiceProvider).loginWithPassword(
          phone: phone,
          password: password,
        );
    await _handleAuthSuccess(result);
  }

  Future<String?> requestOtp(String phone) async {
    return ref.read(apiServiceProvider).requestOtp(phone);
  }

  Future<void> verifyOtp({
    required String phone,
    required String otp,
  }) async {
    final result = await ref.read(apiServiceProvider).verifyOtp(
          phone: phone,
          otp: otp,
        );
    await _handleAuthSuccess(result);
  }

  Future<void> logout() async {
    await ref.read(localStorageProvider).clearAuth();
    ref.read(subscriptionPaywallTriggerProvider.notifier).state = false;
    state = AuthState.unauthenticated();
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);
