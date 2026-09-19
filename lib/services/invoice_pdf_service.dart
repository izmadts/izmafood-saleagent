import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/company_model.dart';
import '../models/sale_model.dart';
import '../utils/formatters.dart';

/// Builds the customer-facing invoice PDF for a sale, entirely on the phone.
///
/// A PDF has to carry its own fonts, so Noto Sans (Latin) and Noto Naskh
/// Arabic (Urdu) are bundled as assets. Product names in this business are
/// often "English + Urdu" in one string, so they're split into per-script
/// runs: the `pdf` package only shapes/reorders Arabic-script text when a
/// text widget is explicitly right-to-left.
class InvoicePdfService {
  InvoicePdfService._();

  static final _arabicChar = RegExp(r'[؀-ۿݐ-ݿﭐ-﷿ﹰ-﻿]');
  static final _neutralChar = RegExp(r'[\s\d\-\(\)\.,/\\:;+%&#*_"؟،؛]');
  static final _trailingSeparator = RegExp(r'[\s\-/\\:;+&#*_"().,]+$');
  static final _num =NumberFormat('#,##0.##', 'en_US');

  static _Fonts? _fontsCache;

  static Future<_Fonts> _loadFonts() async {
    final cached = _fontsCache;
    if (cached != null) return cached;

    Future<pw.Font> load(String path) async => pw.Font.ttf(await rootBundle.load(path));

    final fonts = _Fonts(
      sans: await load('assets/fonts/NotoSans-Regular.ttf'),
      sansBold: await load('assets/fonts/NotoSans-Bold.ttf'),
      naskh: await load('assets/fonts/NotoNaskhArabic-Regular.ttf'),
      naskhBold: await load('assets/fonts/NotoNaskhArabic-Bold.ttf'),
    );
    return _fontsCache = fonts;
  }

  static Future<Uint8List> build({
    required Sale sale,
    required CompanyInfo company,
    String? agentName,
    String? agentPhone,
  }) async {
    final fonts = await _loadFonts();

    final doc = pw.Document(
      title: 'Invoice ${sale.invoiceNo}',
      author: company.name,
      theme: pw.ThemeData.withFont(
        base: fonts.sans,
        bold: fonts.sansBold,
        fontFallback: [fonts.naskh],
      ),
    );

    const brand = PdfColor.fromInt(0xFF1565C0);
    const lightBrand = PdfColor.fromInt(0xFFE3F2FD);
    const grey = PdfColor.fromInt(0xFF616161);
    const lineGrey = PdfColor.fromInt(0xFFBDBDBD);

    pw.Widget mixed(String text, {double size = 10, bool bold = false, PdfColor? color, pw.TextAlign? align}) {
      return _mixedText(text, fonts, size: size, bold: bold, color: color, align: align);
    }

    pw.Widget labelValue(String label, String value, {bool boldValue = false}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.SizedBox(width: 62, child: pw.Text(label, style: const pw.TextStyle(fontSize: 9, color: grey))),
            pw.Expanded(child: mixed(value, size: 10, bold: boldValue)),
          ],
        ),
      );
    }

    pw.Widget totalRow(String label, String value, {bool bold = false, PdfColor? color, double size = 10.5}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(label, style: pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, color: color)),
            pw.Text(value, style: pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, color: color)),
          ],
        ),
      );
    }

    final approvedPayments = sale.payments.where((p) => p.status == 'approved').toList();
    final pendingPayments = sale.payments.where((p) => p.status == 'pending').toList();
    final discountAmount = sale.discountType == 'percentage' ? sale.subTotal * sale.discount / 100 : sale.discount;

    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(34, 34, 34, 40),
          theme: doc.theme,
        ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 8),
          child: pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 8, color: grey),
          ),
        ),
        build: (context) => [
          // ------------------------------------------------ Header
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    mixed(company.name, size: 20, bold: true, color: brand),
                    if (company.address != null) pw.Padding(padding: const pw.EdgeInsets.only(top: 3), child: mixed(company.address!, size: 9, color: grey)),
                    if (company.phone != null) pw.Padding(padding: const pw.EdgeInsets.only(top: 2), child: pw.Text('Tel: ${company.phone}', style: const pw.TextStyle(fontSize: 9, color: grey))),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('INVOICE', style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: brand)),
                  pw.SizedBox(height: 4),
                  pw.Text(sale.invoiceNo, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Date: ${formatDate(sale.saleDate)}', style: const pw.TextStyle(fontSize: 10)),
                  pw.SizedBox(height: 4),
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: pw.BoxDecoration(color: _statusColor(sale), borderRadius: pw.BorderRadius.circular(10)),
                    child: pw.Text(_statusText(sale), style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 10),
          pw.Divider(color: brand, thickness: 1.5),
          pw.SizedBox(height: 8),

          // ------------------------------------------------ Parties
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(color: lightBrand, borderRadius: pw.BorderRadius.circular(6)),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('BILL TO', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: brand)),
                      pw.SizedBox(height: 4),
                      mixed(sale.customer?.name ?? '-', size: 12, bold: true),
                      if ((sale.customer?.phone ?? '').isNotEmpty)
                        pw.Padding(padding: const pw.EdgeInsets.only(top: 2), child: pw.Text('Phone: ${sale.customer!.phone}', style: const pw.TextStyle(fontSize: 9.5))),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(border: pw.Border.all(color: lineGrey), borderRadius: pw.BorderRadius.circular(6)),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text('DETAILS', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: brand)),
                      pw.SizedBox(height: 4),
                      labelValue('Terms', sale.paymentTerm == 'credit' ? 'Credit' : 'Cash', boldValue: true),
                      if ((agentName ?? '').isNotEmpty) labelValue('Sales agent', agentName!),
                      if ((agentPhone ?? '').isNotEmpty) labelValue('Agent phone', agentPhone!),
                    ],
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 14),

          // ------------------------------------------------ Items
          pw.Table(
            border: pw.TableBorder(
              horizontalInside: const pw.BorderSide(color: lineGrey, width: 0.4),
              bottom: const pw.BorderSide(color: lineGrey, width: 0.8),
            ),
            columnWidths: {
              0: const pw.FixedColumnWidth(22),
              1: const pw.FlexColumnWidth(4),
              2: const pw.FixedColumnWidth(50),
              3: const pw.FixedColumnWidth(52),
              4: const pw.FixedColumnWidth(74),
              5: const pw.FixedColumnWidth(66),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: brand),
                children: [
                  _th('#', pw.TextAlign.center),
                  _th('Item', pw.TextAlign.left),
                  _th('Qty', pw.TextAlign.right),
                  _th('Rate', pw.TextAlign.right),
                  // The trade quotes spices per Mun (40 kg) - printed beside
                  // the per-kg rate so a customer can compare at a glance.
                  _th('Rate / Mun\n(40 kg)', pw.TextAlign.right),
                  _th('Amount', pw.TextAlign.right),
                ],
              ),
              for (var i = 0; i < sale.items.length; i++)
                pw.TableRow(
                  children: [
                    _td(pw.Text('${i + 1}', style: const pw.TextStyle(fontSize: 9.5)), pw.Alignment.center),
                    _td(mixed(sale.items[i].productName, size: 10), pw.Alignment.centerLeft),
                    _td(
                      pw.Text(
                        '${_num.format(sale.items[i].quantity)}${_unitSuffix(sale.items[i])}',
                        style: const pw.TextStyle(fontSize: 10),
                      ),
                      pw.Alignment.centerRight,
                    ),
                    _td(pw.Text(_num.format(sale.items[i].unitPrice), style: const pw.TextStyle(fontSize: 10)), pw.Alignment.centerRight),
                    _td(
                      pw.Text(
                        sale.items[i].munRate == null ? '-' : _num.format(sale.items[i].munRate),
                        style: pw.TextStyle(fontSize: 10, color: sale.items[i].munRate == null ? grey : PdfColors.black),
                      ),
                      pw.Alignment.centerRight,
                    ),
                    _td(pw.Text(_num.format(sale.items[i].totalPrice), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)), pw.Alignment.centerRight),
                  ],
                ),
            ],
          ),
          pw.SizedBox(height: 12),

          // ------------------------------------------------ Totals
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: (sale.notes ?? '').trim().isEmpty
                    ? pw.SizedBox()
                    : pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('NOTES', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: brand)),
                          pw.SizedBox(height: 3),
                          mixed(sale.notes!.trim(), size: 9.5, color: grey),
                        ],
                      ),
              ),
              pw.SizedBox(width: 24),
              pw.SizedBox(
                width: 210,
                child: pw.Column(
                  children: [
                    totalRow('Sub total', 'Rs. ${_num.format(sale.subTotal)}'),
                    if (discountAmount > 0) totalRow('Discount', '- Rs. ${_num.format(discountAmount)}'),
                    if (sale.tax > 0) totalRow('Tax', 'Rs. ${_num.format(sale.tax)}'),
                    if (sale.shippingCost > 0) totalRow('Shipping', 'Rs. ${_num.format(sale.shippingCost)}'),
                    pw.Divider(color: lineGrey, thickness: 0.6),
                    totalRow('TOTAL', 'Rs. ${_num.format(sale.totalAmount)}', bold: true, size: 12.5, color: brand),
                    if (sale.paidAmount > 0) totalRow('Paid', 'Rs. ${_num.format(sale.paidAmount)}', color: PdfColors.green800),
                    if (pendingPayments.isNotEmpty)
                      totalRow('Awaiting confirmation', 'Rs. ${_num.format(pendingPayments.fold<double>(0, (s, p) => s + p.amount))}', color: PdfColors.orange800, size: 9.5),
                    pw.Container(
                      margin: const pw.EdgeInsets.only(top: 4),
                      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: pw.BoxDecoration(
                        color: sale.dueAmount > 0 ? const PdfColor.fromInt(0xFFFFEBEE) : const PdfColor.fromInt(0xFFE8F5E9),
                        borderRadius: pw.BorderRadius.circular(4),
                      ),
                      child: totalRow(
                        sale.dueAmount > 0 ? 'BALANCE DUE' : 'FULLY PAID',
                        'Rs. ${_num.format(sale.dueAmount > 0 ? sale.dueAmount : 0)}',
                        bold: true,
                        size: 12,
                        color: sale.dueAmount > 0 ? PdfColors.red800 : PdfColors.green800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // ------------------------------------------------ Payments
          if (approvedPayments.isNotEmpty || pendingPayments.isNotEmpty) ...[
            pw.SizedBox(height: 16),
            pw.Text('PAYMENTS', style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold, color: brand)),
            pw.SizedBox(height: 4),
            pw.Table(
              border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: lineGrey, width: 0.4), bottom: pw.BorderSide(color: lineGrey, width: 0.6)),
              columnWidths: {
                0: const pw.FlexColumnWidth(2),
                1: const pw.FlexColumnWidth(2),
                2: const pw.FlexColumnWidth(2),
                3: const pw.FlexColumnWidth(2),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: lightBrand),
                  children: [
                    _thLight('Date', pw.TextAlign.left),
                    _thLight('Method', pw.TextAlign.left),
                    _thLight('Status', pw.TextAlign.left),
                    _thLight('Amount', pw.TextAlign.right),
                  ],
                ),
                for (final p in [...approvedPayments, ...pendingPayments])
                  pw.TableRow(
                    children: [
                      _td(pw.Text(formatDate(p.paymentDate), style: const pw.TextStyle(fontSize: 9.5)), pw.Alignment.centerLeft),
                      _td(pw.Text(_methodText(p.paymentMethod), style: const pw.TextStyle(fontSize: 9.5)), pw.Alignment.centerLeft),
                      _td(
                        pw.Text(p.status == 'pending' ? 'Awaiting confirmation' : 'Received',
                            style: pw.TextStyle(fontSize: 9, color: p.status == 'pending' ? PdfColors.orange800 : PdfColors.green800)),
                        pw.Alignment.centerLeft,
                      ),
                      _td(pw.Text('Rs. ${_num.format(p.amount)}', style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold)), pw.Alignment.centerRight),
                    ],
                  ),
              ],
            ),
          ],

          pw.SizedBox(height: 26),
          pw.Center(
            child: pw.Text('Thank you for your business!', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold, color: brand)),
          ),
          pw.SizedBox(height: 3),
          pw.Center(
            child: pw.Text('This is a computer generated invoice.', style: const pw.TextStyle(fontSize: 8, color: grey)),
          ),
        ],
      ),
    );

    return doc.save();
  }

  // ---------------------------------------------------------------- helpers

  static pw.Widget _th(String text, pw.TextAlign align) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6),
        child: pw.Text(text, textAlign: align, style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold, color: PdfColors.white)),
      );

  static pw.Widget _thLight(String text, pw.TextAlign align) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
        child: pw.Text(text, textAlign: align, style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold)),
      );

  static pw.Widget _td(pw.Widget child, pw.Alignment alignment) => pw.Container(
        alignment: alignment,
        padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 6),
        child: child,
      );

  /// " kg" after a quantity for weight items (the unit is only ever printed
  /// when the server told us one - never a made-up default).
  static String _unitSuffix(SaleItem item) {
    final unit = (item.unit ?? '').trim();
    return unit.isEmpty ? '' : ' $unit';
  }

  static String _methodText(String method) {
    switch (method) {
      case 'cash':
        return 'Cash';
      case 'bank_transfer':
        return 'Bank transfer';
      case 'cheque':
        return 'Cheque';
      case 'credit_card':
        return 'Credit card';
      default:
        return method;
    }
  }

  static String _statusText(Sale sale) {
    switch (sale.status) {
      case 'paid':
        return 'PAID';
      case 'partial':
        return 'PARTIALLY PAID';
      case 'confirmed':
        return 'CONFIRMED';
      case 'cancelled':
        return 'CANCELLED';
      default:
        return 'PENDING CONFIRMATION';
    }
  }

  static PdfColor _statusColor(Sale sale) {
    switch (sale.status) {
      case 'paid':
        return PdfColors.green700;
      case 'partial':
        return PdfColors.orange700;
      case 'confirmed':
        return PdfColors.blue700;
      case 'cancelled':
        return PdfColors.red700;
      default:
        return PdfColors.grey700;
    }
  }

  /// Renders [text] with correct Urdu/Arabic shaping and direction even when
  /// it mixes scripts ("Coriander Powder پسا دھنیا"): the string is cut into
  /// left-to-right and right-to-left runs, each drawn as its own text widget
  /// with the matching direction and font, laid out in a wrapping row.
  static pw.Widget _mixedText(
    String text,
    _Fonts fonts, {
    required double size,
    bool bold = false,
    PdfColor? color,
    pw.TextAlign? align,
  }) {
    final style = pw.TextStyle(fontSize: size, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal, color: color);

    if (!_arabicChar.hasMatch(text)) {
      return pw.Text(text, style: style, textAlign: align);
    }

    final rtlStyle = pw.TextStyle(
      font: bold ? fonts.naskhBold : fonts.naskh,
      // Punctuation/digits that end up inside an Urdu run (a hyphen, a
      // number) aren't in Noto Naskh Arabic and drew as an empty box -
      // fall back to Noto Sans for those.
      fontFallback: [bold ? fonts.sansBold : fonts.sans],
      fontSize: size + 1.5,
      color: color,
    );

    final runs = <_Run>[];
    final buffer = StringBuffer();
    bool? rtl;

    void flush() {
      final value = buffer.toString().trim();
      if (value.isNotEmpty) runs.add(_Run(value, rtl ?? false));
      buffer.clear();
    }

    for (final rune in text.runes) {
      final ch = String.fromCharCode(rune);
      if (_neutralChar.hasMatch(ch)) {
        buffer.write(ch);
        continue;
      }
      final isArabic = _arabicChar.hasMatch(ch);
      if (rtl != null && rtl != isArabic) flush();
      rtl = isArabic;
      buffer.write(ch);
    }
    flush();

    // A separator between an Urdu run and the English run after it ("Urdu -
    // English") gets glued to the end of the Urdu run, and in an RTL run a
    // trailing "-" is drawn on its far left, i.e. *before* the Urdu. Hand such
    // trailing separators over to the start of the following LTR run instead.
    for (var i = 0; i < runs.length - 1; i++) {
      if (!runs[i].rtl || runs[i + 1].rtl) continue;
      final match = _trailingSeparator.firstMatch(runs[i].text);
      if (match == null) continue;
      final body = runs[i].text.substring(0, match.start).trim();
      if (body.isEmpty) continue;
      runs[i + 1] = _Run('${match.group(0)!.trim()} ${runs[i + 1].text}', false);
      runs[i] = _Run(body, true);
    }

    return pw.Wrap(
      spacing: 4,
      runSpacing: 1,
      crossAxisAlignment: pw.WrapCrossAlignment.center,
      children: [
        for (final run in runs)
          run.rtl
              ? pw.Text(run.text, style: rtlStyle, textDirection: pw.TextDirection.rtl)
              : pw.Text(run.text, style: style),
      ],
    );
  }
}

class _Fonts {
  final pw.Font sans;
  final pw.Font sansBold;
  final pw.Font naskh;
  final pw.Font naskhBold;
  const _Fonts({required this.sans, required this.sansBold, required this.naskh, required this.naskhBold});
}

class _Run {
  final String text;
  final bool rtl;
  const _Run(this.text, this.rtl);
}
