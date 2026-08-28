import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/sale_provider.dart';
import '../utils/formatters.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import '../providers/locale_provider.dart';

class SaleDetailScreen extends StatefulWidget {
  final int saleId;

  const SaleDetailScreen({super.key, required this.saleId});

  @override
  State<SaleDetailScreen> createState() => _SaleDetailScreenState();
}

class _SaleDetailScreenState extends State<SaleDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SaleProvider>().getSaleDetail(widget.saleId);
    });
  }

  Future<void> _showAddPaymentDialog(SaleProvider saleProvider) async {
    final loc = context.read<LocaleProvider>();
    final sale = saleProvider.currentSale;
    if (sale == null) return;

    final amountController = TextEditingController(text: sale.dueAmount.toString());
    final referenceController = TextEditingController();
    String paymentMethod = 'cash';
    DateTime paymentDate = DateTime.now();
    String? dialogError;

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(loc.t('sale_detail_add_payment_title')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${loc.t('sale_detail_due_amount_label')}: ${formatCurrency(sale.dueAmount)}', style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 12),
                TextField(
                  controller: amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: loc.t('sale_detail_amount_label'), border: const OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: paymentMethod,
                  decoration: InputDecoration(labelText: loc.t('sale_detail_payment_method_label'), border: const OutlineInputBorder()),
                  items: [
                    DropdownMenuItem(value: 'cash', child: Text(loc.t('create_sale_cash'))),
                    DropdownMenuItem(value: 'bank_transfer', child: Text(loc.t('sale_detail_bank_transfer'))),
                    DropdownMenuItem(value: 'cheque', child: Text(loc.t('sale_detail_cheque'))),
                    DropdownMenuItem(value: 'credit_card', child: Text(loc.t('sale_detail_credit_card'))),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => paymentMethod = v);
                  },
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: dialogContext,
                      initialDate: paymentDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) setDialogState(() => paymentDate = picked);
                  },
                  icon: const Icon(Icons.calendar_today, size: 16),
                  label: Text(apiDate(paymentDate)),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: referenceController,
                  decoration: InputDecoration(labelText: loc.t('sale_detail_reference_no_label'), border: const OutlineInputBorder()),
                ),
                if (dialogError != null) ...[
                  const SizedBox(height: 8),
                  Text(dialogError!, style: const TextStyle(color: Colors.red, fontSize: 12)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(loc.t('common_cancel'))),
            ElevatedButton(
              onPressed: () async {
                final amount = double.tryParse(amountController.text) ?? 0;
                if (amount <= 0 || amount > sale.dueAmount) {
                  setDialogState(() => dialogError = loc.t('sale_detail_invalid_amount_error').replaceAll('{max}', sale.dueAmount.toString()));
                  return;
                }
                final success = await saleProvider.addPayment(
                  saleId: sale.id,
                  amount: amount,
                  paymentDate: paymentDate,
                  paymentMethod: paymentMethod,
                  referenceNo: referenceController.text.trim(),
                );
                if (success && dialogContext.mounted) {
                  Navigator.pop(dialogContext);
                } else {
                  setDialogState(() => dialogError = saleProvider.formError);
                }
              },
              child: Text(loc.t('common_save')),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(SaleProvider saleProvider, int saleId) async {
    final loc = context.read<LocaleProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(loc.t('sale_detail_delete_confirm_title')),
        content: Text(loc.t('sale_detail_delete_confirm_body')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(loc.t('common_cancel_short'))),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(loc.t('common_delete'), style: const TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final success = await saleProvider.deleteSale(saleId);
      if (mounted) {
        if (success) {
          Navigator.pop(context);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(saleProvider.error ?? loc.t('sale_detail_delete_failed'))),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final saleProvider = context.watch<SaleProvider>();
    final loc = context.watch<LocaleProvider>();
    final sale = saleProvider.currentSale;

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.t('sale_detail_title')),
        actions: [
          if (sale != null && sale.isEditable) ...[
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () async {
                saleProvider.startEditSale(sale);
                final saved = await Navigator.pushNamed(context, '/create-sale');
                if (saved == true) saleProvider.getSaleDetail(sale.id);
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: () => _confirmDelete(saleProvider, sale.id),
            ),
          ],
        ],
      ),
      floatingActionButton: (sale != null && sale.dueAmount > 0)
          ? FloatingActionButton.extended(
              onPressed: () => _showAddPaymentDialog(saleProvider),
              icon: const Icon(Icons.payments),
              label: Text(loc.t('sale_detail_add_payment_title')),
            )
          : null,
      body: saleProvider.isLoadingDetail
          ? const Center(child: CircularProgressIndicator())
          : sale == null
              ? ErrorStateView(
                  message: saleProvider.error ?? loc.t('sale_detail_not_found'),
                  onRetry: () => saleProvider.getSaleDetail(widget.saleId),
                )
              : RefreshIndicator(
                  onRefresh: () => saleProvider.getSaleDetail(widget.saleId),
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${loc.t('sale_detail_invoice_prefix')}: ${sale.invoiceNo}',
                                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                      ),
                                      StatusBadge(status: sale.status, label: sale.statusLabel),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text('${loc.t('sale_detail_customer_prefix')}: ${sale.customer?.name ?? '-'}'),
                                  const SizedBox(height: 4),
                                  Text('${loc.t('sale_detail_date_prefix')}: ${formatDate(sale.saleDate)}'),
                                  const SizedBox(height: 4),
                                  Text('${loc.t('create_sale_payment_term_label')}: ${sale.paymentTerm == 'cash' ? loc.t('create_sale_cash') : loc.t('create_sale_credit')}'),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          Text(loc.t('sale_detail_products_label'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: sale.items.length,
                            itemBuilder: (context, index) {
                              final item = sale.items[index];
                              return Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(item.productName, style: const TextStyle(fontWeight: FontWeight.bold)),
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text('${loc.t('create_sale_quantity_label')}: ${item.quantity}'),
                                          Text('${loc.t('sale_detail_price_prefix')}: ${formatCurrency(item.unitPrice)}'),
                                          Text('${loc.t('sale_detail_total_prefix')}: ${formatCurrency(item.totalPrice)}',
                                              style: const TextStyle(fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 16),

                          Text(loc.t('sale_detail_payments_label'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          if (sale.payments.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Text(loc.t('sale_detail_no_payments'), style: TextStyle(color: Colors.grey.shade600)),
                            )
                          else
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: sale.payments.length,
                              itemBuilder: (context, index) {
                                final payment = sale.payments[index];
                                // A pending payment hasn't posted to the
                                // ledger yet (awaiting admin approval); a
                                // rejected one never will. Both need to read
                                // differently from a normal, already-applied
                                // payment so it's not mistaken for money
                                // already collected/credited.
                                final isPending = payment.status == 'pending';
                                final isRejected = payment.status == 'rejected';
                                return Card(
                                  child: ListTile(
                                    leading: Icon(
                                      isRejected ? Icons.cancel : (isPending ? Icons.hourglass_top : Icons.receipt_long),
                                      color: isRejected ? Colors.red : (isPending ? Colors.orange : Colors.green),
                                    ),
                                    title: Text(formatCurrency(payment.amount)),
                                    subtitle: Text('${formatDate(payment.paymentDate)} • ${payment.paymentMethod}'),
                                    trailing: isPending
                                        ? Chip(label: Text(loc.t('sale_detail_pending_approval_chip'), style: const TextStyle(fontSize: 11)), backgroundColor: const Color(0x1FFF9800))
                                        : isRejected
                                            ? Chip(label: Text(loc.t('sale_detail_rejected_chip'), style: const TextStyle(fontSize: 11)), backgroundColor: const Color(0x1FF44336))
                                            : null,
                                  ),
                                );
                              },
                            ),
                          const SizedBox(height: 16),

                          Card(
                            color: Colors.blue.shade50,
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _summaryRow(loc.t('sale_detail_subtotal'), formatCurrency(sale.subTotal)),
                                  _summaryRow(loc.t('create_sale_discount_label'), formatCurrency(sale.discount)),
                                  _summaryRow(loc.t('create_sale_tax_label'), formatCurrency(sale.tax)),
                                  _summaryRow(loc.t('sale_detail_shipping'), formatCurrency(sale.shippingCost)),
                                  const Divider(),
                                  _summaryRow(loc.t('sale_detail_total_amount'), formatCurrency(sale.totalAmount), bold: true),
                                  _summaryRow(loc.t('sale_detail_paid_amount'), formatCurrency(sale.paidAmount)),
                                  _summaryRow(loc.t('sale_detail_due'), formatCurrency(sale.dueAmount),
                                      color: sale.dueAmount > 0 ? Colors.red : Colors.green),
                                  const Divider(),
                                  _summaryRow(loc.t('sale_detail_commission'), formatCurrency(sale.commissionAmount)),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 80),
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }

  Widget _summaryRow(String label, String value, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: bold ? 16 : 14)),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              fontSize: bold ? 16 : 14,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
