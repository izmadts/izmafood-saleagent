import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/payment_model.dart';
import '../models/sale_model.dart';
import '../providers/locale_provider.dart';
import '../providers/payment_provider.dart';
import '../utils/formatters.dart';
import '../utils/labels.dart';
import '../widgets/add_payment_sheet.dart';
import '../widgets/agent_topbar_actions.dart';
import '../widgets/app_drawer.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';

/// Dedicated place to collect money against the invoices this agent created:
/// the "Collect" tab lists invoices that still have a balance (with a
/// Receive Payment action), the "History" tab lists everything already
/// submitted with its approval state.
class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _outstandingScroll = ScrollController();
  final _historyScroll = ScrollController();
  final _searchController = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchController.clear();
      context.read<PaymentProvider>()
        ..loadOutstanding(search: '')
        ..loadHistory();
    });
    _outstandingScroll.addListener(() {
      if (_outstandingScroll.position.pixels >= _outstandingScroll.position.maxScrollExtent - 200) {
        context.read<PaymentProvider>().loadMoreOutstanding();
      }
    });
    _historyScroll.addListener(() {
      if (_historyScroll.position.pixels >= _historyScroll.position.maxScrollExtent - 200) {
        context.read<PaymentProvider>().loadMoreHistory();
      }
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _tabController.dispose();
    _outstandingScroll.dispose();
    _historyScroll.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) context.read<PaymentProvider>().loadOutstanding(search: value);
    });
  }

  Future<void> _openSale(int saleId) async {
    await Navigator.pushNamed(context, '/sale-detail', arguments: saleId);
    if (mounted) context.read<PaymentProvider>().refreshAll();
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    final provider = context.watch<PaymentProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.t('payments_title')),
        actions: [
          topBarIconButton(
            icon: Icons.refresh,
            tooltip: 'Refresh',
            onPressed: () => provider.refreshAll(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: loc.t('payments_tab_collect')),
            Tab(text: loc.t('payments_tab_history')),
          ],
        ),
      ),
      drawer: const AppDrawer(currentRoute: '/payments'),
      body: Column(
        children: [
          _SummaryStrip(summary: provider.summary, loc: loc),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildCollectTab(provider, loc),
                _buildHistoryTab(provider, loc),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- Collect

  Widget _buildCollectTab(PaymentProvider provider, LocaleProvider loc) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _searchController,
            onChanged: _onSearchChanged,
            decoration: InputDecoration(
              hintText: loc.t('payments_search_hint'),
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              isDense: true,
            ),
          ),
        ),
        Expanded(
          child: provider.isLoadingOutstanding && provider.outstanding.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : provider.outstandingError != null && provider.outstanding.isEmpty
                  ? ErrorStateView(message: provider.outstandingError!, onRetry: () => provider.loadOutstanding())
                  : RefreshIndicator(
                      onRefresh: () => provider.refreshAll(),
                      child: provider.outstanding.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                SizedBox(
                                  height: 320,
                                  child: EmptyStateView(icon: Icons.task_alt, message: loc.t('payments_no_outstanding')),
                                ),
                              ],
                            )
                          : ListView.builder(
                              controller: _outstandingScroll,
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.only(bottom: 24),
                              itemCount: provider.outstanding.length + (provider.hasMoreOutstanding ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index >= provider.outstanding.length) {
                                  return const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Center(child: CircularProgressIndicator()),
                                  );
                                }
                                return _InvoiceCard(
                                  sale: provider.outstanding[index],
                                  loc: loc,
                                  onOpen: () => _openSale(provider.outstanding[index].id),
                                  onReceive: () => showAddPaymentSheet(context, sale: provider.outstanding[index]),
                                );
                              },
                            ),
                    ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------- History

  Widget _buildHistoryTab(PaymentProvider provider, LocaleProvider loc) {
    final filters = <String?, String>{
      null: loc.t('status_all'),
      'pending': loc.t('payments_status_pending'),
      'approved': loc.t('payments_status_approved'),
      'rejected': loc.t('payments_status_rejected'),
    };

    return Column(
      children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: filters.entries.map((e) {
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text(e.value),
                  selected: provider.statusFilter == e.key,
                  onSelected: (_) => provider.loadHistory(status: e.key),
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: provider.isLoadingHistory && provider.history.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : provider.historyError != null && provider.history.isEmpty
                  ? ErrorStateView(message: provider.historyError!, onRetry: () => provider.loadHistory(keepFilter: true))
                  : RefreshIndicator(
                      onRefresh: () => provider.refreshAll(),
                      child: provider.history.isEmpty
                          ? ListView(
                              physics: const AlwaysScrollableScrollPhysics(),
                              children: [
                                SizedBox(
                                  height: 320,
                                  child: EmptyStateView(icon: Icons.receipt_long, message: loc.t('payments_no_history')),
                                ),
                              ],
                            )
                          : ListView.builder(
                              controller: _historyScroll,
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.only(bottom: 24),
                              itemCount: provider.history.length + (provider.hasMoreHistory ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index >= provider.history.length) {
                                  return const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Center(child: CircularProgressIndicator()),
                                  );
                                }
                                final p = provider.history[index];
                                return _PaymentTile(payment: p, loc: loc, onTap: () => _openSale(p.saleId));
                              },
                            ),
                    ),
        ),
      ],
    );
  }
}

// =========================================================================

class _SummaryStrip extends StatelessWidget {
  final PaymentSummary summary;
  final LocaleProvider loc;
  const _SummaryStrip({required this.summary, required this.loc});

  @override
  Widget build(BuildContext context) {
    Widget tile(String label, double value, Color color, IconData icon) {
      return Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(formatCurrency(value), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: color)),
              ),
              const SizedBox(height: 2),
              Text(label, textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Row(
        children: [
          tile(loc.t('payments_outstanding_label'), summary.outstandingTotal, Colors.red.shade700, Icons.hourglass_bottom),
          tile(loc.t('payments_pending_label'), summary.pendingTotal, Colors.orange.shade800, Icons.pending_actions),
          tile(loc.t('payments_approved_label'), summary.approvedTotal, Colors.green.shade700, Icons.verified),
        ],
      ),
    );
  }
}

class _InvoiceCard extends StatelessWidget {
  final Sale sale;
  final LocaleProvider loc;
  final VoidCallback onOpen;
  final VoidCallback onReceive;

  const _InvoiceCard({required this.sale, required this.loc, required this.onOpen, required this.onReceive});

  @override
  Widget build(BuildContext context) {
    Widget stat(String label, String value, {Color? color}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
              const SizedBox(height: 2),
              Text(value, style: TextStyle(fontWeight: FontWeight.bold, color: color)),
            ],
          ),
        );

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(sale.invoiceNo, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  ),
                  StatusBadge(status: sale.status, label: sale.statusLabel),
                ],
              ),
              const SizedBox(height: 4),
              Text(sale.customer?.name ?? '-', style: TextStyle(color: Colors.grey.shade800)),
              Text(formatDate(sale.saleDate), style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              const SizedBox(height: 10),
              Row(
                children: [
                  stat(loc.t('payments_invoice_total'), formatMoney(sale.totalAmount)),
                  stat(loc.t('payments_paid'), formatMoney(sale.paidAmount), color: Colors.green.shade700),
                  stat(loc.t('payments_due'), formatMoney(sale.dueAmount), color: Colors.red.shade700),
                ],
              ),
              if (sale.pendingPaymentsTotal > 0) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.hourglass_top, size: 14, color: Colors.orange.shade800),
                      const SizedBox(width: 6),
                      Text(
                        '${loc.t('payments_pending_short')}: ${formatMoney(sale.pendingPaymentsTotal)}',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.orange.shade800),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: sale.canReceivePayment
                    ? ElevatedButton.icon(
                        onPressed: onReceive,
                        icon: const Icon(Icons.add_card, size: 20),
                        label: Text('${loc.t('payments_receive_button')}  (${formatMoney(sale.collectableAmount)})'),
                      )
                    : OutlinedButton.icon(
                        onPressed: null,
                        icon: const Icon(Icons.hourglass_top, size: 18),
                        label: Text(loc.t('payments_fully_submitted'), textAlign: TextAlign.center),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentTile extends StatelessWidget {
  final PaymentRecord payment;
  final LocaleProvider loc;
  final VoidCallback onTap;

  const _PaymentTile({required this.payment, required this.loc, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isPending = payment.status == 'pending';
    final isRejected = payment.status == 'rejected';
    final color = isRejected ? Colors.red.shade700 : (isPending ? Colors.orange.shade800 : Colors.green.shade700);
    final icon = isRejected ? Icons.cancel : (isPending ? Icons.hourglass_top : Icons.check_circle);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(backgroundColor: color.withValues(alpha: 0.12), child: Icon(icon, color: color)),
        title: Text(formatMoney(payment.amount), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        subtitle: Text(
          '${payment.invoiceNo} • ${payment.customerName}\n${formatDate(payment.paymentDate)} • ${paymentMethodLabel(loc, payment.paymentMethod)}',
        ),
        isThreeLine: true,
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
          child: Text(paymentStatusLabel(loc, payment.status), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold, color: color)),
        ),
      ),
    );
  }
}
