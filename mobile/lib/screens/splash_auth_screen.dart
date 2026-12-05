import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/api_constants.dart';
import '../core/localization/app_localizations.dart';
import '../core/theme/app_theme.dart';
import '../providers/app_providers.dart';
import '../providers/auth_provider.dart';
import '../widgets/app_feedback.dart';

class SplashAuthScreen extends ConsumerStatefulWidget {
  const SplashAuthScreen({super.key});

  @override
  ConsumerState<SplashAuthScreen> createState() => _SplashAuthScreenState();
}

class _SplashAuthScreenState extends ConsumerState<SplashAuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _businessCtrl = TextEditingController();
  final _ownerCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _upiCtrl = TextEditingController();

  bool _isRegisterMode = false;
  bool _isOtpMode = false;
  bool _otpSent = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _otpCtrl.dispose();
    _businessCtrl.dispose();
    _ownerCtrl.dispose();
    _cityCtrl.dispose();
    _upiCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSubmitting = true);

    try {
      final notifier = ref.read(authProvider.notifier);
      final lang = ref.read(localeProvider);
      if (_isRegisterMode) {
        await notifier.register(
          businessName: _businessCtrl.text.trim(),
          ownerName: _ownerCtrl.text.trim(),
          phone: _phoneCtrl.text.trim(),
          password: _passwordCtrl.text.trim(),
          city: _cityCtrl.text.trim(),
          upiId: _upiCtrl.text.trim(),
        );
        if (mounted) {
          AppFeedback.showSuccess(
            context,
            lang == 'hi'
                ? 'स्वागत है! 15 दिन का फ्री ट्रायल शुरू हो गया।'
                : 'Welcome! Your 15-day free trial is active.',
          );
        }
      } else if (_isOtpMode) {
        if (!_otpSent) {
          final devOtp = await notifier.requestOtp(_phoneCtrl.text.trim());
          setState(() => _otpSent = true);
          if (mounted) {
            AppFeedback.showSuccess(
              context,
              devOtp != null
                  ? 'OTP Sent (Dev OTP: $devOtp)'
                  : (lang == 'hi'
                      ? 'OTP आपके नंबर पर भेज दिया गया!'
                      : 'OTP sent to ${_phoneCtrl.text.trim()}!'),
            );
          }
        } else {
          await notifier.verifyOtp(
            phone: _phoneCtrl.text.trim(),
            otp: _otpCtrl.text.trim(),
          );
          if (mounted) {
            AppFeedback.showSuccess(
              context,
              lang == 'hi' ? 'लॉगिन सफल रहा!' : 'Logged in successfully!',
            );
          }
        }
      } else {
        await notifier.loginWithPassword(
          phone: _phoneCtrl.text.trim(),
          password: _passwordCtrl.text.trim(),
        );
        if (mounted) {
          AppFeedback.showSuccess(
            context,
            lang == 'hi' ? 'लॉगिन सफल रहा!' : 'Logged in successfully!',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        AppFeedback.showError(context, e.toString());
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _openServerUrlDialog() async {
    final storage = ref.read(localStorageProvider);
    final ctrl = TextEditingController(
      text: storage.apiBaseUrl ?? ApiConstants.baseUrl,
    );
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('API Server URL'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Backend Base URL',
            hintText: 'https://your-api.onrender.com/api/v1',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await storage.saveApiBaseUrl('');
              if (ctx.mounted) Navigator.of(ctx).pop();
              if (mounted) {
                AppFeedback.showSuccess(context, 'Server URL reset to default.');
              }
            },
            child: const Text('Reset Default'),
          ),
          FilledButton(
            onPressed: () async {
              await storage.saveApiBaseUrl(ctrl.text.trim());
              if (ctx.mounted) Navigator.of(ctx).pop();
              if (mounted) {
                AppFeedback.showSuccess(context, 'Server URL saved!');
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider);
    final t = (String k) => AppLocalizations.tr(lang, k);

    return Scaffold(
      backgroundColor: AppTheme.warmCream,
      appBar: AppBar(
        title: Text(t('app_title')),
        actions: [
          IconButton(
            tooltip: 'Server URL',
            icon: const Icon(Icons.dns_outlined, color: Colors.white),
            onPressed: _openServerUrlDialog,
          ),
          TextButton.icon(
            onPressed: () => ref.read(localeProvider.notifier).toggleLanguage(),
            icon: const Icon(Icons.translate, color: Colors.white),
            label: Text(
              lang == 'en' ? 'हिंदी' : 'EN',
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(Icons.festival, size: 52, color: AppTheme.primarySaffron),
                        const SizedBox(height: 8),
                        Text(
                          t('app_title'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.deepMaroon,
                          ),
                        ),
                        Text(
                          t('tagline'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppTheme.textMuted, fontSize: 13),
                        ),
                        const SizedBox(height: 20),
                        SegmentedButton<bool>(
                          segments: [
                            ButtonSegment(value: false, label: Text(t('login'))),
                            const ButtonSegment(value: true, label: Text('Signup (15d Trial)')),
                          ],
                          selected: {_isRegisterMode},
                          onSelectionChanged: (sel) {
                            setState(() {
                              _isRegisterMode = sel.first;
                              _otpSent = false;
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                        if (_isRegisterMode) ...[
                          TextFormField(
                            controller: _businessCtrl,
                            decoration: InputDecoration(labelText: t('business_name')),
                            validator: (v) =>
                                (v == null || v.trim().length < 2) ? 'Required' : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _ownerCtrl,
                            decoration: InputDecoration(labelText: t('owner_name')),
                            validator: (v) =>
                                (v == null || v.trim().length < 2) ? 'Required' : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _cityCtrl,
                            decoration: InputDecoration(labelText: t('city')),
                            validator: (v) =>
                                (v == null || v.trim().length < 2) ? 'Required' : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _upiCtrl,
                            decoration: InputDecoration(labelText: t('upi_id')),
                          ),
                          const SizedBox(height: 12),
                        ],
                        TextFormField(
                          controller: _phoneCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: t('phone'),
                            prefixText: '+91 ',
                          ),
                          validator: (v) =>
                              (v == null || v.trim().length < 10) ? 'Enter 10-digit mobile' : null,
                        ),
                        const SizedBox(height: 12),
                        if (_isRegisterMode || !_isOtpMode)
                          TextFormField(
                            controller: _passwordCtrl,
                            obscureText: true,
                            decoration: InputDecoration(labelText: t('password')),
                            validator: (v) =>
                                (v == null || v.length < 6) ? 'Min 6 characters' : null,
                          ),
                        if (!_isRegisterMode && _isOtpMode && _otpSent)
                          TextFormField(
                            controller: _otpCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(labelText: t('enter_otp')),
                            validator: (v) =>
                                (v == null || v.trim().length < 4) ? 'Enter OTP' : null,
                          ),
                        const SizedBox(height: 18),
                        ElevatedButton(
                          onPressed: _isSubmitting ? null : _submit,
                          child: _isSubmitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  _isRegisterMode
                                      ? t('register')
                                      : (_isOtpMode && !_otpSent ? t('send_otp') : t('login')),
                                ),
                        ),
                        if (!_isRegisterMode) ...[
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: () {
                              setState(() {
                                _isOtpMode = !_isOtpMode;
                                _otpSent = false;
                              });
                            },
                            child: Text(_isOtpMode ? t('use_password') : t('use_otp')),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
