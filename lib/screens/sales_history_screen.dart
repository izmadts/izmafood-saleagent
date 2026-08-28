import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/sale_provider.dart';
import '../utils/formatters.dart';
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
                                  child: ListTile(
                                    leading: Icon(Icons.receipt, color: statusColor(sale.status)),
                                    title: Text('${loc.t('sale_detail_invoice_prefix')}: ${sale.invoiceNo}'),
                                    subtitle: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(sale.customer?.name ?? '-'),
                                        const SizedBox(height: 4),
                                        Text(formatDate(sale.saleDate), style: const TextStyle(fontSize: 12)),
                                      ],
                                    ),
                                    trailing: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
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
                                    onTap: () async {
                                      await Navigator.pushNamed(context, '/sale-detail', arguments: sale.id);
                                      if (context.mounted) context.read<SaleProvider>().refresh();
                                    },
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
