import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/sale_model.dart';
import '../providers/locale_provider.dart';
import '../providers/payment_provider.dart';
import '../utils/formatters.dart';

/// Bottom sheet for recording a payment against one of the agent's invoices.
/// Shared by the Payments screen, Sales History rows and Sale Detail so the
/// rule is identical everywhere: the amount can never exceed what is still
/// collectable on the invoice (what's owed minus payments already waiting for
/// admin approval). Returns true if a payment was submitted.
Future<bool> showAddPaymentSheet(BuildContext context, {required Sale sale}) async {
  final loc = context.read<LocaleProvider>();
  final messenger = ScaffoldMessenger.of(context);

  final submitted = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _AddPaymentSheet(sale: sale),
  );

  if (submitted == true) {
    messenger.showSnackBar(SnackBar(
      backgroundColor: Colors.green.shade700,
      content: Text(loc.t('add_payment_success')),
    ));
    return true;
  }
  return false;
}

class _AddPaymentSheet extends StatefulWidget {
  final Sale sale;
  const _AddPaymentSheet({required this.sale});

  @override
  State<_AddPaymentSheet> createState() => _AddPaymentSheetState();
}

class _AddPaymentSheetState extends State<_AddPaymentSheet> {
  late final TextEditingController _amountController;
  final _referenceController = TextEditingController();
  final _notesController = TextEditingController();

  String _method = 'cash';
  DateTime _date = DateTime.now();
  bool _submitting = false;
  String? _serverError;

  double get _collectable => widget.sale.collectableAmount;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(text: plainAmount(_collectable));
  }

  @override
  void dispose() {
    _amountController.dispose();
    _referenceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  double get _amount => double.tryParse(_amountController.text.trim()) ?? 0;

  /// The reason the current amount can't be submitted, or null if it's fine.
  String? _validationMessage(LocaleProvider loc) {
    final amount = _amount;
    if (amount <= 0) return loc.t('add_payment_zero_error');
    if (amount > _collectable + 0.005) {
      var msg = loc.t('add_payment_over_error').replaceAll('{max}', formatMoney(_collectable));
      if (widget.sale.pendingPaymentsTotal > 0) {
        msg += '\n${loc.t('add_payment_over_pending_note').replaceAll('{pending}', formatMoney(widget.sale.pendingPaymentsTotal))}';
      }
      return msg;
    }
    return null;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _submit(LocaleProvider loc) async {
    if (_validationMessage(loc) != null || _submitting) return;

    setState(() {
      _submitting = true;
      _serverError = null;
    });

    final error = await context.read<PaymentProvider>().submitPayment(
          saleId: widget.sale.id,
          amount: _amount,
          paymentDate: _date,
          paymentMethod: _method,
          referenceNo: _referenceController.text.trim(),
          notes: _notesController.text.trim(),
        );

    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _submitting = false;
        _serverError = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    final sale = widget.sale;
    final validation = _validationMessage(loc);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.payments, color: Colors.blue.shade700),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(loc.t('add_payment_title'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
                IconButton(
                  tooltip: loc.t('common_close'),
                  icon: const Icon(Icons.close),
                  onPressed: _submitting ? null : () => Navigator.pop(context, false),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Invoice summary - so the agent can see exactly what the cap is
            // based on.
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.blue.shade100),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${loc.t('sale_detail_invoice_prefix')}: ${sale.invoiceNo}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  if (sale.customer != null) Text(sale.customer!.name, style: TextStyle(color: Colors.grey.shade700)),
                  const SizedBox(height: 8),
                  _line(loc.t('payments_invoice_total'), formatMoney(sale.totalAmount)),
                  _line(loc.t('payments_paid'), formatMoney(sale.paidAmount)),
                  if (sale.pendingPaymentsTotal > 0)
                    _line(loc.t('payments_pending_short'), formatMoney(sale.pendingPaymentsTotal), color: Colors.orange.shade800),
                  const Divider(height: 16),
                  _line(loc.t('payments_can_collect'), formatMoney(_collectable), bold: true, color: Colors.green.shade700),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Full width on purpose: the "cannot collect more than..." message
            // is long, and sharing this row with a button cut it off.
            TextField(
              controller: _amountController,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
              onChanged: (_) => setState(() => _serverError = null),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                labelText: loc.t('add_payment_amount_label'),
                prefixText: 'Rs. ',
                border: const OutlineInputBorder(),
                helperText: '${loc.t('add_payment_max_hint')}: ${formatMoney(_collectable)}',
                errorText: validation,
                errorMaxLines: 5,
                suffixIcon: Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: TextButton(
                    onPressed: () => setState(() => _amountController.text = plainAmount(_collectable)),
                    child: Text(loc.t('add_payment_full_balance')),
                  ),
                ),
                suffixIconConstraints: const BoxConstraints(minHeight: 40),
              ),
            ),
            const SizedBox(height: 14),

            DropdownButtonFormField<String>(
              initialValue: _method,
              decoration: InputDecoration(labelText: loc.t('sale_detail_payment_method_label'), border: const OutlineInputBorder()),
              items: [
                DropdownMenuItem(value: 'cash', child: Text(loc.t('create_sale_cash'))),
                DropdownMenuItem(value: 'bank_transfer', child: Text(loc.t('sale_detail_bank_transfer'))),
                DropdownMenuItem(value: 'cheque', child: Text(loc.t('sale_detail_cheque'))),
                DropdownMenuItem(value: 'credit_card', child: Text(loc.t('sale_detail_credit_card'))),
              ],
              onChanged: (v) => setState(() => _method = v ?? 'cash'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(Icons.calendar_today, size: 18),
              label: Text(apiDate(_date)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _referenceController,
              decoration: InputDecoration(labelText: loc.t('sale_detail_reference_no_label'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: InputDecoration(labelText: loc.t('add_payment_notes_label'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 14),

            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.amber.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.amber.shade200)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 18, color: Colors.amber.shade900),
                  const SizedBox(width: 8),
                  Expanded(child: Text(loc.t('add_payment_approval_note'), style: TextStyle(fontSize: 12.5, color: Colors.amber.shade900))),
                ],
              ),
            ),

            if (_serverError != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.red.shade200)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_serverError!, style: TextStyle(color: Colors.red.shade800))),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _submitting ? null : () => Navigator.pop(context, false),
                    child: Text(loc.t('common_cancel')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: (validation != null || _submitting) ? null : () => _submit(loc),
                    icon: _submitting
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.send),
                    label: Text(loc.t('add_payment_submit')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(String label, String value, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade700)),
          Text(value, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.w600, fontSize: bold ? 16 : 14, color: color)),
        ],
      ),
    );
  }
}
