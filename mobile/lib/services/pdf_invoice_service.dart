import 'dart:io';
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/booking.dart';
import '../models/vendor.dart';

class PdfInvoiceService {
  static final DateFormat _dateFmt = DateFormat('dd MMM yyyy');

  static Future<Uint8List> buildBookingPdfBytes({
    required VendorModel vendor,
    required BookingModel booking,
    bool isQuotation = false,
  }) async {
    final doc = pw.Document();
    final title = isQuotation ? 'ESTIMATE / QUOTATION' : 'RENTAL INVOICE / BILL';
    final totalPaid = booking.payments.fold<double>(0.0, (sum, p) => sum + p.amount);
    final grandTotal = booking.totalAmount + booking.damageCharges;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(14),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#7C2D12'),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      vendor.businessName,
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Prop: ${vendor.ownerName} | ${vendor.city}',
                      style: const pw.TextStyle(color: PdfColors.white, fontSize: 10),
                    ),
                    pw.Text(
                      'Phone: +91 ${vendor.phone}',
                      style: const pw.TextStyle(color: PdfColors.white, fontSize: 10),
                    ),
                  ],
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: pw.BoxDecoration(
                    color: PdfColor.fromHex('#D97706'),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text(
                    title,
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text('BILL TO:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10)),
                    pw.SizedBox(height: 3),
                    pw.Text(booking.customerName, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
                    pw.Text('Phone: +91 ${booking.customerPhone}', style: const pw.TextStyle(fontSize: 10)),
                    pw.Text('Venue: ${booking.eventAddress}', style: const pw.TextStyle(fontSize: 10)),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('Booking ID: #${booking.id.substring(0, 8).toUpperCase()}', style: const pw.TextStyle(fontSize: 10)),
                  pw.Text(
                    'Event: ${_dateFmt.format(booking.startDate)} - ${_dateFmt.format(booking.endDate)}',
                    style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.Text('Duration: ${booking.daysCount} Day(s)', style: const pw.TextStyle(fontSize: 10)),
                  pw.Text('Status: ${booking.status.toUpperCase()}', style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white, fontSize: 10),
            headerDecoration: pw.BoxDecoration(color: PdfColor.fromHex('#D97706')),
            cellStyle: const pw.TextStyle(fontSize: 10),
            cellAlignment: pw.Alignment.centerLeft,
            headers: ['Item', 'Qty', 'Rate/Day (INR)', 'Days', 'Amount (INR)'],
            data: booking.items.map((item) {
              final lineTotal = item.bookedQty * item.rateApplied * booking.daysCount;
              return [
                item.itemName,
                '${item.bookedQty}',
                'Rs. ${item.rateApplied.toStringAsFixed(2)}',
                '${booking.daysCount}',
                'Rs. ${lineTotal.toStringAsFixed(2)}',
              ];
            }).toList(),
          ),
          pw.SizedBox(height: 16),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.end,
            children: [
              pw.Container(
                width: 240,
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  border: pw.Border.all(color: PdfColors.grey400),
                  borderRadius: pw.BorderRadius.circular(4),
                ),
                child: pw.Column(
                  children: [
                    _summaryRow('Rental Subtotal:', 'Rs. ${booking.totalAmount.toStringAsFixed(2)}'),
                    if (booking.damageCharges > 0)
                      _summaryRow('Damage Charges:', 'Rs. ${booking.damageCharges.toStringAsFixed(2)}'),
                    _summaryRow('Grand Total:', 'Rs. ${grandTotal.toStringAsFixed(2)}', bold: true),
                    _summaryRow('Paid / Advance:', 'Rs. ${totalPaid.toStringAsFixed(2)}'),
                    pw.Divider(),
                    _summaryRow(
                      'Balance Due:',
                      'Rs. ${booking.balanceAmount.toStringAsFixed(2)}',
                      bold: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#FFFBEB'),
              border: pw.Border.all(color: PdfColor.fromHex('#D97706')),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'UPI PAYMENT DETAILS',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  vendor.upiId != null && vendor.upiId!.isNotEmpty
                      ? 'Pay via GPay / PhonePe / Paytm to UPI ID: ${vendor.upiId}'
                      : 'Pay via GPay / PhonePe / Paytm to Phone: +91 ${vendor.phone}',
                  style: const pw.TextStyle(fontSize: 10),
                ),
                pw.SizedBox(height: 2),
                pw.Text(
                  'Please share payment screenshot on WhatsApp after transfer.',
                  style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _summaryRow(String label, String value, {bool bold = false}) {
    final style = pw.TextStyle(
      fontSize: bold ? 11 : 10,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [pw.Text(label, style: style), pw.Text(value, style: style)],
      ),
    );
  }

  static Future<File> savePdfToTempFile({
    required Uint8List bytes,
    required String filename,
  }) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }
}
