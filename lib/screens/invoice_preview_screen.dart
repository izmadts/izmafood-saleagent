import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../models/company_model.dart';
import '../models/sale_model.dart';
import '../providers/auth_provider.dart';
import '../providers/locale_provider.dart';
import '../services/api_client.dart';
import '../services/api_service.dart';
import '../services/invoice_pdf_service.dart';
import '../utils/formatters.dart';
import '../widgets/state_views.dart';

/// Shows the invoice PDF for a sale and lets the agent share it with the
/// customer (WhatsApp etc. via the system share sheet), save a copy where
/// they choose, or print it.
class InvoicePreviewScreen extends StatefulWidget {
  final int saleId;
  const InvoicePreviewScreen({super.key, required this.saleId});

  @override
  State<InvoicePreviewScreen> createState() => _InvoicePreviewScreenState();
}

class _InvoicePreviewScreenState extends State<InvoicePreviewScreen> {
  // Business details rarely change - fetched once per app session.
  static CompanyInfo? _companyCache;

  final ApiService _api = ApiService();
  Sale? _sale;
  Uint8List? _bytes;
  String? _error;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final loc = context.read<LocaleProvider>();
    final agent = context.read<AuthProvider>().agent;
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final sale = await _api.getSaleDetail(widget.saleId);
      if (sale.status == 'cancelled') {
        throw ApiException(0, loc.t('invoice_cancelled_note'));
      }

      var company = _companyCache;
      if (company == null) {
        try {
          company = await _api.getCompany();
          _companyCache = company;
        } catch (_) {
          // Letterhead is a nice-to-have - never block the invoice on it.
          company = CompanyInfo.fallback;
        }
      }

      final bytes = await InvoicePdfService.build(
        sale: sale,
        company: company,
        agentName: agent?.name,
        agentPhone: agent?.phone,
      );

      if (!mounted) return;
      setState(() {
        _sale = sale;
        _bytes = bytes;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '${loc.t('invoice_build_failed')}\n$e';
        _loading = false;
      });
    }
  }

  String get _fileName {
    final safe = (_sale?.invoiceNo ?? 'invoice').replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return 'Invoice-$safe.pdf';
  }

  Future<void> _share() async {
    final bytes = _bytes;
    final sale = _sale;
    if (bytes == null || sale == null || _busy) return;
    final loc = context.read<LocaleProvider>();
    setState(() => _busy = true);
    try {
      await Printing.sharePdf(
        bytes: bytes,
        filename: _fileName,
        subject: 'Invoice ${sale.invoiceNo}',
        body: 'Invoice ${sale.invoiceNo} - Total ${formatMoney(sale.totalAmount)}'
            '${sale.dueAmount > 0 ? ', Balance due ${formatMoney(sale.dueAmount)}' : ', Paid in full'}',
      );
    } catch (e) {
      _snack(loc.t('invoice_build_failed'), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final bytes = _bytes;
    if (bytes == null || _busy) return;
    final loc = context.read<LocaleProvider>();
    setState(() => _busy = true);
    try {
      final path = await FlutterFileDialog.saveFile(
        params: SaveFileDialogParams(data: bytes, fileName: _fileName, mimeTypesFilter: const ['application/pdf']),
      );
      // null = the agent closed the picker without choosing a place.
      if (path != null) _snack(loc.t('invoice_saved'));
    } catch (e) {
      _snack(loc.t('invoice_save_failed'), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _print() async {
    final bytes = _bytes;
    if (bytes == null || _busy) return;
    final loc = context.read<LocaleProvider>();
    try {
      await Printing.layoutPdf(onLayout: (_) async => bytes, name: _fileName);
    } catch (e) {
      _snack(loc.t('invoice_build_failed'), error: true);
    }
  }

  void _snack(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: error ? Colors.red.shade700 : Colors.green.shade700,
      content: Text(message),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(_sale == null ? loc.t('invoice_preview_title') : '${loc.t('invoice_preview_title')} ${_sale!.invoiceNo}'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _load)
              : PdfPreview(
                  build: (_) async => _bytes!,
                  useActions: false,
                  canChangePageFormat: false,
                  canChangeOrientation: false,
                  canDebug: false,
                  allowPrinting: false,
                  allowSharing: false,
                  pdfFileName: _fileName,
                  loadingWidget: const CircularProgressIndicator(),
                ),
      bottomNavigationBar: (_loading || _error != null)
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                decoration: BoxDecoration(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 8, offset: const Offset(0, -2))],
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: ElevatedButton.icon(
                        onPressed: _busy ? null : _share,
                        icon: const Icon(Icons.share),
                        label: Text(loc.t('invoice_share')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _save,
                        icon: const Icon(Icons.download),
                        label: Text(loc.t('invoice_save')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    IconButton.outlined(
                      tooltip: loc.t('invoice_print'),
                      onPressed: _busy ? null : _print,
                      icon: const Icon(Icons.print),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
