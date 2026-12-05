import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/booking.dart';
import '../models/vendor.dart';
import 'pdf_invoice_service.dart';

class WhatsAppShareService {
  static final DateFormat _dateFmt = DateFormat('dd MMM yyyy');

  static String buildWhatsAppSummaryText({
    required VendorModel vendor,
    required BookingModel booking,
  }) {
    final upiLine = (vendor.upiId != null && vendor.upiId!.isNotEmpty)
        ? 'UPI ID: ${vendor.upiId}'
        : 'UPI/Phone: +91 ${vendor.phone}';

    return '''
Namaste ${booking.customerName} ji,
Greetings from *${vendor.businessName}*!

Booking ID: #${booking.id.substring(0, 8).toUpperCase()}
Event Dates: ${_dateFmt.format(booking.startDate)} to ${_dateFmt.format(booking.endDate)} (${booking.daysCount} days)
Venue: ${booking.eventAddress}

Total Amount: ₹${(booking.totalAmount + booking.damageCharges).toStringAsFixed(0)}
Balance Due: ₹${booking.balanceAmount.toStringAsFixed(0)}

$upiLine
Thank you for your business!
''';
  }

  static Future<void> shareBookingPdf({
    required VendorModel vendor,
    required BookingModel booking,
    bool isQuotation = false,
  }) async {
    final bytes = await PdfInvoiceService.buildBookingPdfBytes(
      vendor: vendor,
      booking: booking,
      isQuotation: isQuotation,
    );
    final file = await PdfInvoiceService.savePdfToTempFile(
      bytes: bytes,
      filename: 'tent_bill_${booking.id.substring(0, 8)}.pdf',
    );
    final summary = buildWhatsAppSummaryText(vendor: vendor, booking: booking);

    await Share.shareXFiles(
      [XFile(file.path)],
      text: summary,
      subject: '${vendor.businessName} - ${isQuotation ? "Quotation" : "Invoice"}',
    );
  }

  static Future<void> openDirectWhatsAppMessage({
    required VendorModel vendor,
    required BookingModel booking,
  }) async {
    final text = Uri.encodeComponent(
      buildWhatsAppSummaryText(vendor: vendor, booking: booking),
    );
    final phone = booking.customerPhone.replaceAll(RegExp(r'\D'), '');
    final uri = Uri.parse('https://wa.me/91$phone?text=$text');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
