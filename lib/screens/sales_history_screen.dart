import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/sale_provider.dart';
import '../utils/formatters.dart';
import '../widgets/add_payment_sheet.dart';
import '../widgets/app_drawer.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import '../providers/locale_provider.dart';

class SalesHistoryScreen extends StatefulWidget {
  const SalesHistoryScreen({super.key});

  @override
  State<SalesHistoryScreen> createState() => _SalesHistoryScreenState();
}

class _SalesHistoryScreenState extends State<SalesHistoryScreen> {
  final _scrollController = ScrollController();
  String? _statusFilter;

  Map<String?, String> _statuses(LocaleProvider loc) => {
        null: loc.t('status_all'),
        'draft': loc.t('status_draft'),
        'confirmed': loc.t('status_confirmed'),
        'partial': loc.t('status_partial'),
        'paid': loc.t('status_paid'),
        'cancelled': loc.t('status_cancelled'),
      };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<SaleProvider>().getSales();
    });
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
        context.read<SaleProvider>().loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saleProvider = context.watch<SaleProvider>();
    final loc = context.watch<LocaleProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(loc.t('drawer_sales_history'))),
      drawer: const AppDrawer(currentRoute: '/sales'),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          context.read<SaleProvider>().startNewSale();
          Navigator.pushNamed(context, '/create-sale');
        },
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: _statuses(loc).entries.map((entry) {
                final selected = _statusFilter == entry.key;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: ChoiceChip(
                    label: Text(entry.value),
                    selected: selected,
                    onSelected: (_) {
                      setState(() => _statusFilter = entry.key);
                      context.read<SaleProvider>().getSales(status: entry.key);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          Expanded(
            child: saleProvider.isLoading && saleProvider.sales.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : saleProvider.error != null && saleProvider.sales.isEmpty
                    ? ErrorStateView(message: saleProvider.error!, onRetry: () => saleProvider.refresh())
                    : saleProvider.sales.isEmpty
                        ? EmptyStateView(icon: Icons.history, message: loc.t('sales_history_no_sales'))
                        : RefreshIndicator(
                            onRefresh: () => saleProvider.refresh(),
                            child: ListView.builder(
                              controller: _scrollController,
                              padding: const EdgeInsets.only(bottom: 88), // keep the last card clear of the FAB
                              itemCount: saleProvider.sales.length + (saleProvider.hasMore ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index >= saleProvider.sales.length) {
                                  return const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Center(child: CircularProgressIndicator()),
                                  );
                                }
                                final sale = saleProvider.sales[index];
                                return Card(
                                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  child: Column(
                                    children: [
                                      InkWell(
                                        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                                        onTap: () async {
                                          await Navigator.pushNamed(context, '/sale-detail', arguments: sale.id);
                                          if (context.mounted) context.read<SaleProvider>().refresh();
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                                          child: Row(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Padding(
                                                padding: const EdgeInsets.only(top: 2, right: 12),
                                                child: Icon(Icons.receipt, color: statusColor(sale.status)),
                                              ),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      '${loc.t('sale_detail_invoice_prefix')}: ${sale.invoiceNo}',
                                                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(sale.customer?.name ?? '-'),
                                                    const SizedBox(height: 2),
                                                    Text(formatDate(sale.saleDate), style: const TextStyle(fontSize: 12)),
                                                    if (sale.dueAmount > 0 && sale.status != 'cancelled') ...[
                                                      const SizedBox(height: 4),
                                                      Text(
                                                        '${loc.t('payments_due')}: ${formatMoney(sale.dueAmount)}'
                                                        '${sale.pendingPaymentsTotal > 0 ? '  •  ${loc.t('payments_pending_short')}: ${formatMoney(sale.pendingPaymentsTotal)}' : ''}',
                                                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.red.shade700),
                                                      ),
                                                    ],
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Column(
                                                crossAxisAlignment: CrossAxisAlignment.end,
                                                children: [
                                                  Text(
                                                    formatCurrency(sale.totalAmount),
                                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  StatusBadge(status: sale.status, label: sale.statusLabel),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      if (sale.status != 'cancelled')
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                                          child: Row(
                                            children: [
                                              if (sale.canReceivePayment)
                                                Expanded(
                                                  child: ElevatedButton.icon(
                                                    style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 8)),
                                                    onPressed: () async {
                                                      final saleProvider = context.read<SaleProvider>();
                                                      final done = await showAddPaymentSheet(context, sale: sale);
                                                      if (done && context.mounted) saleProvider.refresh();
                                                    },
                                                    icon: const Icon(Icons.add_card, size: 18),
                                                    label: Text(loc.t('sales_history_add_payment')),
                                                  ),
                                                ),
                                              if (sale.canReceivePayment) const SizedBox(width: 10),
                                              Expanded(
                                                child: OutlinedButton.icon(
                                                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 8)),
                                                  onPressed: () => Navigator.pushNamed(context, '/invoice', arguments: sale.id),
                                                  icon: const Icon(Icons.picture_as_pdf, size: 18),
                                                  label: Text(loc.t('invoice_pdf_button')),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}
