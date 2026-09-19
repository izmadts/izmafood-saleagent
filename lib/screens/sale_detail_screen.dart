import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/sale_model.dart';
import '../providers/sale_provider.dart';
import '../providers/payment_provider.dart';
import '../utils/formatters.dart';
import '../utils/labels.dart';
import '../widgets/add_payment_sheet.dart';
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

  Future<void> _addPayment(SaleProvider saleProvider, Sale sale) async {
    final submitted = await showAddPaymentSheet(context, sale: sale);
    if (submitted && mounted) {
      // Balances on this invoice changed - reload it (and the Payments
      // screen's lists, which the submit already refreshed in the background).
      saleProvider.getSaleDetail(sale.id);
      context.read<PaymentProvider>().refreshAll();
    }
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

  void _openInvoice(Sale sale) {
    Navigator.pushNamed(context, '/invoice', arguments: sale.id);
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
          if (sale != null && sale.status != 'cancelled')
            IconButton(
              tooltip: loc.t('invoice_pdf_button'),
              icon: const Icon(Icons.picture_as_pdf),
              onPressed: () => _openInvoice(sale),
            ),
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
      floatingActionButton: (sale != null && sale.canReceivePayment)
          ? FloatingActionButton.extended(
              onPressed: () => _addPayment(saleProvider, sale),
              icon: const Icon(Icons.payments),
              label: Text(loc.t('add_payment_title')),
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
                      padding: EdgeInsets.fromLTRB(16, 16, 16, sale.canReceivePayment ? 88 : 16), // clear of the payment FAB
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
                                    children: [
                                      // Expanded: on a phone with a larger font
                                      // the long invoice number ran into the
                                      // status badge ("RIGHT OVERFLOWED BY
                                      // 26 PIXELS").
                                      Expanded(
                                        child: Text(
                                          '${loc.t('sale_detail_invoice_prefix')}: ${sale.invoiceNo}',
                                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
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
                                      // Wrap, not Row: three values side by
                                      // side overflow on a narrow phone or a
                                      // large font; Wrap drops one to the next
                                      // line instead.
                                      Wrap(
                                        spacing: 16,
                                        runSpacing: 4,
                                        children: [
                                          Text('${loc.t('create_sale_quantity_label')}: ${plainAmount(item.quantity)}'),
                                          Text('${loc.t('sale_detail_price_prefix')}: ${formatMoney(item.unitPrice)}'),
                                          Text('${loc.t('sale_detail_total_prefix')}: ${formatMoney(item.totalPrice)}',
                                              style: const TextStyle(fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                      // Reference price the trade quotes in.
                                      if (item.munRate != null) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          '${loc.t('sale_detail_mun_rate')}: ${formatMoney(item.munRate!)}',
                                          style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
                                        ),
                                      ],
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
                                    title: Text(formatMoney(payment.amount)),
                                    subtitle: Text('${formatDate(payment.paymentDate)} • ${paymentMethodLabel(loc, payment.paymentMethod)}'),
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
                                  _summaryRow(loc.t('sale_detail_total_amount'), formatMoney(sale.totalAmount), bold: true),
                                  _summaryRow(loc.t('sale_detail_paid_amount'), formatMoney(sale.paidAmount)),
                                  if (sale.pendingPaymentsTotal > 0)
                                    _summaryRow(loc.t('payments_pending_short'), formatMoney(sale.pendingPaymentsTotal), color: Colors.orange.shade800),
                                  _summaryRow(loc.t('sale_detail_due'), formatMoney(sale.dueAmount),
                                      color: sale.dueAmount > 0 ? Colors.red : Colors.green),
                                  const Divider(),
                                  _summaryRow(loc.t('sale_detail_commission'), formatCurrency(sale.commissionAmount)),
                                ],
                              ),
                            ),
                          ),

                          if (sale.status != 'cancelled') ...[
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: OutlinedButton.icon(
                                onPressed: () => _openInvoice(sale),
                                icon: const Icon(Icons.picture_as_pdf),
                                label: Text(loc.t('invoice_pdf_button'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                              ),
                            ),
                          ],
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
