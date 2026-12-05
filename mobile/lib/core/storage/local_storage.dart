import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class LocalStorageService {
  static const _keyAccessToken = 'access_token';
  static const _keyRefreshToken = 'refresh_token';
  static const _keyVendorJson = 'vendor_json';
  static const _keyLanguage = 'language_pref';
  static const _keyApiBaseUrl = 'api_base_url';

  final SharedPreferences _prefs;

  LocalStorageService(this._prefs);

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _prefs.setString(_keyAccessToken, accessToken);
    await _prefs.setString(_keyRefreshToken, refreshToken);
  }

  String? get accessToken => _prefs.getString(_keyAccessToken);
  String? get refreshToken => _prefs.getString(_keyRefreshToken);

  Future<void> saveVendorJson(Map<String, dynamic> vendor) async {
    await _prefs.setString(_keyVendorJson, jsonEncode(vendor));
  }

  Map<String, dynamic>? get vendorJson {
    final raw = _prefs.getString(_keyVendorJson);
    if (raw == null || raw.isEmpty) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> saveLanguage(String langCode) async {
    await _prefs.setString(_keyLanguage, langCode);
  }

  String get language => _prefs.getString(_keyLanguage) ?? 'en';

  Future<void> saveApiBaseUrl(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      await _prefs.remove(_keyApiBaseUrl);
    } else {
      await _prefs.setString(_keyApiBaseUrl, trimmed);
    }
  }

  String? get apiBaseUrl => _prefs.getString(_keyApiBaseUrl);

  Future<void> clearAuth() async {
    await _prefs.remove(_keyAccessToken);
    await _prefs.remove(_keyRefreshToken);
    await _prefs.remove(_keyVendorJson);
  }
}
