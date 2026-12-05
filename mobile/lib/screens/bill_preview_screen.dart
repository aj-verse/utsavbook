import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../core/localization/app_localizations.dart';
import '../core/theme/app_theme.dart';
import '../models/booking.dart';
import '../providers/app_providers.dart';
import '../providers/auth_provider.dart';
import '../services/pdf_invoice_service.dart';
import '../services/whatsapp_share_service.dart';
import '../widgets/app_feedback.dart';

class BillPreviewScreen extends ConsumerStatefulWidget {
  final BookingModel booking;

  const BillPreviewScreen({super.key, required this.booking});

  @override
  ConsumerState<BillPreviewScreen> createState() => _BillPreviewScreenState();
}

class _BillPreviewScreenState extends ConsumerState<BillPreviewScreen> {
  bool _isQuotation = false;
  bool _isSharing = false;
  bool _isOpeningChat = false;

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider);
    final t = (String k) => AppLocalizations.tr(lang, k);
    final vendor = ref.watch(authProvider).vendor;

    if (vendor == null) {
      return const Scaffold(body: Center(child: Text('Vendor session unavailable')));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(t('whatsapp_bill')),
        actions: [
          Row(
            children: [
              const Text('Quote', style: TextStyle(fontSize: 12)),
              Switch(
                value: _isQuotation,
                onChanged: (v) => setState(() => _isQuotation = v),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PdfPreview(
              canChangeOrientation: false,
              canChangePageFormat: false,
              build: (_) => PdfInvoiceService.buildBookingPdfBytes(
                vendor: vendor,
                booking: widget.booking,
                isQuotation: _isQuotation,
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.successGreen,
                      ),
                      icon: _isSharing
                          ? AppFeedback.spinner()
                          : const Icon(Icons.share),
                      label: Text(_isSharing ? 'Preparing PDF...' : t('share_whatsapp')),
                      onPressed: _isSharing
                          ? null
                          : () async {
                              setState(() => _isSharing = true);
                              try {
                                await WhatsAppShareService.shareBookingPdf(
                                  vendor: vendor,
                                  booking: widget.booking,
                                  isQuotation: _isQuotation,
                                );
                                if (mounted) {
                                  AppFeedback.showSuccess(
                                    this.context,
                                    lang == 'hi'
                                        ? 'बिल PDF शेयर के लिए तैयार है!'
                                        : 'Invoice PDF ready to share!',
                                  );
                                }
                              } catch (e) {
                                if (mounted) {
                                  AppFeedback.showError(this.context, e.toString());
                                }
                              } finally {
                                if (mounted) setState(() => _isSharing = false);
                              }
                            },
                    ),
                  ),
                  const SizedBox(width: 10),
                  IconButton.filled(
                    tooltip: 'WhatsApp Text Reminder',
                    icon: _isOpeningChat
                        ? AppFeedback.spinner()
                        : const Icon(Icons.chat),
                    onPressed: _isOpeningChat
                        ? null
                        : () async {
                            setState(() => _isOpeningChat = true);
                            try {
                              await WhatsAppShareService.openDirectWhatsAppMessage(
                                vendor: vendor,
                                booking: widget.booking,
                              );
                              if (mounted) {
                                AppFeedback.showSuccess(
                                  this.context,
                                  lang == 'hi'
                                      ? 'WhatsApp मैसेज खुल रहा है!'
                                      : 'Opening WhatsApp reminder!',
                                );
                              }
                            } catch (e) {
                              if (mounted) {
                                AppFeedback.showError(this.context, e.toString());
                              }
                            } finally {
                              if (mounted) setState(() => _isOpeningChat = false);
                            }
                          },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
