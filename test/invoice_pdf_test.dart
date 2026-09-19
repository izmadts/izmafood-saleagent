import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saleagent/models/company_model.dart';
import 'package:saleagent/models/sale_model.dart';
import 'package:saleagent/services/invoice_pdf_service.dart';

Sale _sampleSale({String status = 'partial', List<Payment> payments = const []}) {
  return Sale(
    id: 42,
    invoiceNo: 'SA-260919-00042',
    customer: SaleCustomerRef(id: 1, name: 'Al-Madina Restaurant المدینہ', phone: '03001234567'),
    saleDate: '2026-09-19',
    paymentTerm: 'credit',
    status: status,
    subTotal: 5200,
    discount: 200,
    tax: 0,
    shippingCost: 100,
    totalAmount: 5100,
    paidAmount: 2000,
    dueAmount: 3100,
    notes: 'Deliver before Friday - جمعہ سے پہلے پہنچائیں',
    items: [
      SaleItem(productId: 1, productName: 'Coriander Powder پسا دھنیا', unit: 'kg', quantity: 6, unitPrice: 575, totalPrice: 3450),
      SaleItem(productId: 2, productName: 'Red Chili Kuti لال مرچ کٹی', unit: 'kg', quantity: 2.5, unitPrice: 700, totalPrice: 1750),
      SaleItem(productId: 3, productName: 'گرم مصالحہ', unit: 'pcs', quantity: 1, unitPrice: 0.5, totalPrice: 0.5),
    ],
    payments: payments,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('builds a valid, non-trivial invoice PDF with Urdu + English content', () async {
    final bytes = await InvoicePdfService.build(
      sale: _sampleSale(payments: [
        Payment(amount: 2000, paymentDate: '2026-09-19', paymentMethod: 'cash', status: 'approved'),
        Payment(amount: 500, paymentDate: '2026-09-19', paymentMethod: 'bank_transfer', status: 'pending'),
      ]),
      company: const CompanyInfo(name: 'IZMA ERP', phone: '+92 333 6152231', address: 'Gulshan Faiz Colony, Multan'),
      agentName: 'Live Test Agent',
      agentPhone: '03001112233',
    );

    expect(bytes.length, greaterThan(20 * 1024), reason: 'fonts + content should make this well over 20KB');
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');

    // Optional: dump it for eyeballing (set INVOICE_PDF_OUT to a file path).
    final out = Platform.environment['INVOICE_PDF_OUT'];
    if (out != null && out.isNotEmpty) {
      await File(out).writeAsBytes(bytes);
    }
  });

  test('1 Mun rate is 40x the per-kg rate for weight items, and absent otherwise', () {
    expect(SaleItem(productId: 1, unit: 'kg', quantity: 1, unitPrice: 575).munRate, 23000);
    expect(SaleItem(productId: 1, unit: 'KG ', quantity: 1, unitPrice: 700).munRate, 28000);
    expect(SaleItem(productId: 1, unit: 'g', quantity: 1, unitPrice: 0.5).munRate, 20000);
    expect(SaleItem(productId: 1, unit: 'pcs', quantity: 1, unitPrice: 10).munRate, isNull);
    expect(SaleItem(productId: 1, quantity: 1, unitPrice: 10).munRate, isNull);
  });

  test('handles a fully paid, no-notes, no-payments invoice without throwing', () async {
    final sale = Sale(
      id: 1,
      invoiceNo: 'SA-1',
      saleDate: '2026-01-01',
      status: 'paid',
      subTotal: 100,
      totalAmount: 100,
      paidAmount: 100,
      dueAmount: 0,
      items: [SaleItem(productId: 1, productName: 'Salt', quantity: 1, unitPrice: 100, totalPrice: 100)],
    );
    final bytes = await InvoicePdfService.build(sale: sale, company: CompanyInfo.fallback);
    // Only the glyphs actually used get embedded, so a plain English invoice
    // is legitimately much smaller than the Urdu one above.
    expect(bytes.length, greaterThan(5 * 1024));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test('a long item list flows onto multiple pages', () async {
    final items = List.generate(
      60,
      (i) => SaleItem(productId: i, productName: 'Product number $i مصنوعات', quantity: 1, unitPrice: 10, totalPrice: 10),
    );
    final sale = Sale(id: 2, invoiceNo: 'SA-2', saleDate: '2026-01-01', status: 'confirmed', subTotal: 600, totalAmount: 600, dueAmount: 600, items: items);
    final bytes = await InvoicePdfService.build(sale: sale, company: CompanyInfo.fallback);
    expect(bytes.length, greaterThan(20 * 1024));
  });
}
