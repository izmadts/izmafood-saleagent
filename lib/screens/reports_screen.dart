import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/report_provider.dart';
import '../utils/formatters.dart';
import '../widgets/app_drawer.dart';
import '../widgets/dashboard_card.dart';
import '../widgets/simple_bar_chart.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import '../providers/locale_provider.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<ReportProvider>();
      provider.load();
      provider.loadSalesReport();
      provider.loadCommissionReport();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    return Scaffold(
      appBar: AppBar(
        title: Text(loc.t('drawer_reports')),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: [
            Tab(text: loc.t('golden_club_tab_overview')),
            Tab(text: loc.t('dashboard_sales_word')),
            Tab(text: loc.t('drawer_commissions')),
            Tab(text: loc.t('reports_tab_target')),
          ],
        ),
      ),
      drawer: const AppDrawer(currentRoute: '/reports'),
      body: TabBarView(
        controller: _tabController,
        children: const [
          _OverviewTab(),
          _SalesReportTab(),
          _CommissionReportTab(),
          _TargetReportTab(),
        ],
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportProvider>();
    final loc = context.watch<LocaleProvider>();
    final overview = provider.overview;

    if (provider.isLoading && overview == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (provider.error != null && overview == null) {
      return ErrorStateView(message: provider.error!, onRetry: () => context.read<ReportProvider>().refresh());
    }
    if (overview == null) {
      return EmptyStateView(icon: Icons.bar_chart, message: loc.t('dashboard_no_data'));
    }

    return RefreshIndicator(
      onRefresh: () => context.read<ReportProvider>().refresh(),
      child: GridView.count(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        padding: const EdgeInsets.all(16),
        children: [
          DashboardCard(
              title: loc.t('golden_club_total_customers'), value: '${overview.totalCustomers}', icon: Icons.people, color: Colors.blue),
          DashboardCard(
              title: loc.t('reports_active_customers'),
              value: '${overview.activeCustomers}',
              icon: Icons.person_pin,
              color: Colors.green),
          DashboardCard(
              title: loc.t('dashboard_total_sales'), value: formatCurrency(overview.totalSales), icon: Icons.shopping_cart, color: Colors.purple),
          DashboardCard(
              title: loc.t('dashboard_total_commission'), value: formatCurrency(overview.totalCommission), icon: Icons.payments, color: Colors.teal),
          DashboardCard(
              title: loc.t('reports_month_sales'),
              value: formatCurrency(overview.monthlySales),
              icon: Icons.calendar_month,
              color: Colors.orange),
          DashboardCard(
              title: loc.t('reports_month_commission'),
              value: formatCurrency(overview.monthlyCommission),
              icon: Icons.today,
              color: Colors.indigo),
        ],
      ),
    );
  }
}

class _SalesReportTab extends StatelessWidget {
  const _SalesReportTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportProvider>();
    final loc = context.watch<LocaleProvider>();
    final summary = provider.salesReportSummary;

    if (provider.isLoadingSalesReport && provider.salesReport.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: () => context.read<ReportProvider>().loadSalesReport(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (summary != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _row(loc.t('sale_detail_total_amount'), formatCurrency(summary.totalAmount)),
                    _row(loc.t('reports_amount_received'), formatCurrency(summary.totalPaid)),
                    _row(loc.t('sale_detail_due'), formatCurrency(summary.totalDue)),
                    _row(loc.t('dashboard_total_sales'), '${summary.count}'),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          if (provider.salesReport.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: EmptyStateView(icon: Icons.receipt_long, message: loc.t('sales_history_no_sales')),
            )
          else
            ...provider.salesReport.map((sale) => Card(
                  child: ListTile(
                    isThreeLine: true, // room for the price + status badge column
                    title: Text(sale.invoiceNo),
                    subtitle: Text('${sale.customer?.name ?? '-'} • ${formatDate(sale.saleDate)}'),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(formatCurrency(sale.totalAmount), style: const TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        StatusBadge(status: sale.status, label: sale.statusLabel),
                      ],
                    ),
                  ),
                )),
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(label), Text(value, style: const TextStyle(fontWeight: FontWeight.bold))],
        ),
      );
}

class _CommissionReportTab extends StatelessWidget {
  const _CommissionReportTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportProvider>();
    final loc = context.watch<LocaleProvider>();
    final summary = provider.commissionReportSummary;

    if (provider.isLoadingCommissionReport && provider.commissionReport.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: () => context.read<ReportProvider>().loadCommissionReport(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (summary != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _row(loc.t('commissions_total_earned'), formatCurrency(summary.totalEarned)),
                    _row(loc.t('status_paid'), formatCurrency(summary.totalPaid)),
                    _row(loc.t('sale_detail_due'), formatCurrency(summary.totalDue)),
                    _row(loc.t('reports_entries'), '${summary.count}'),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 12),
          if (provider.commissionReport.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: EmptyStateView(icon: Icons.payments_outlined, message: loc.t('commissions_none_found')),
            )
          else
            ...provider.commissionReport.map((c) => Card(
                  child: ListTile(
                    title: Text(formatCurrency(c.amount)),
                    subtitle: Text('${c.description ?? c.referenceType}\n${formatDate(c.createdAt)}'),
                    isThreeLine: true,
                    trailing: Text(
                      c.isPaid ? loc.t('status_paid') : loc.t('sale_detail_due'),
                      style: TextStyle(color: c.isPaid ? Colors.green : Colors.orange, fontWeight: FontWeight.bold),
                    ),
                  ),
                )),
        ],
      ),
    );
  }

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(label), Text(value, style: const TextStyle(fontWeight: FontWeight.bold))],
        ),
      );
}

class _TargetReportTab extends StatelessWidget {
  const _TargetReportTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportProvider>();
    final loc = context.watch<LocaleProvider>();
    final target = provider.targetReport;

    if (provider.isLoading && target == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (target == null) {
      return EmptyStateView(icon: Icons.flag, message: loc.t('dashboard_no_data'));
    }

    return RefreshIndicator(
      onRefresh: () => context.read<ReportProvider>().refresh(),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(loc.t('reports_month_target'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 12),
                  LinearProgressIndicator(
                    value: (target.currentMonth.achievementPct / 100).clamp(0, 1),
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  const SizedBox(height: 8),
                  Text('${target.currentMonth.achievementPct.toStringAsFixed(1)}% ${loc.t('reports_complete_suffix')}'),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('${loc.t('dashboard_sales_word')}: ${formatCurrency(target.currentMonth.sales)}'),
                      Text('${loc.t('reports_tab_target')}: ${formatCurrency(target.currentMonth.target)}'),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('${loc.t('reports_bonus_prefix')}: ${formatCurrency(target.currentMonth.bonus)}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(loc.t('reports_monthly_performance'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 16),
                  SimpleBarChart(
                    labels: target.monthlyBreakdown.map((m) => m.monthName.substring(0, 3)).toList(),
                    values: target.monthlyBreakdown.map((m) => m.achieved).toList(),
                    color: Colors.indigo,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
