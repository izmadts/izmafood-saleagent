import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/dashboard_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/sale_provider.dart';
import '../utils/formatters.dart';
import '../widgets/agent_topbar_actions.dart';
import '../widgets/app_drawer.dart';
import '../widgets/dashboard_card.dart';
import '../widgets/simple_bar_chart.dart';
import '../widgets/state_views.dart';
import '../providers/locale_provider.dart';
import '../providers/task_provider.dart';
import '../widgets/task_reminder.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<DashboardProvider>().getDashboard();
      _loadTasks();
    });
  }

  /// Loads "Aaj ka Kaam" and, once per day, pops up what was left over
  /// (broken promises / customers still waiting).
  Future<void> _loadTasks() async {
    final tasks = context.read<TaskProvider>();
    await tasks.load();
    if (!mounted) return;
    await maybeShowDailyTaskPopup(context, tasks);
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final dashboardProvider = context.watch<DashboardProvider>();
    final loc = context.watch<LocaleProvider>();
    final dashboard = dashboardProvider.dashboard;

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.t('drawer_dashboard')),
        actions: [
          topBarIconButton(
            icon: Icons.refresh,
            tooltip: 'Refresh',
            onPressed: () => dashboardProvider.refresh(),
          ),
          ...agentTopBarActions(context, agent: authProvider.agent),
        ],
      ),
      drawer: const AppDrawer(currentRoute: '/home'),
      body: RefreshIndicator(
        onRefresh: () async {
          context.read<TaskProvider>().load();
          await dashboardProvider.refresh();
        },
        child: dashboardProvider.isLoading && dashboard == null
            ? const Center(child: CircularProgressIndicator())
            : dashboardProvider.error != null && dashboard == null
                ? ErrorStateView(
                    message: dashboardProvider.error!,
                    onRetry: () => dashboardProvider.refresh(),
                  )
                : dashboard == null
                    ? EmptyStateView(icon: Icons.dashboard, message: loc.t('dashboard_no_data'))
                    : SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${loc.t('dashboard_welcome')}${loc.isEnglish ? ', ' : '، '}${authProvider.agent?.name ?? loc.t('dashboard_default_user')}',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              const SizedBox(height: 16),
                              const TodayTasksCard(),
                              const SizedBox(height: 16),

                              // KPI Cards
                              GridView.count(
                                crossAxisCount: 2,
                                crossAxisSpacing: 16,
                                mainAxisSpacing: 16,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                children: [
                                  DashboardCard(
                                    title: loc.t('dashboard_total_sales'),
                                    value: formatCurrency(dashboard.totalSales),
                                    icon: Icons.shopping_cart,
                                    color: Colors.blue,
                                  ),
                                  DashboardCard(
                                    title: loc.t('dashboard_pending_amount'),
                                    value: formatCurrency(dashboard.totalDue),
                                    icon: Icons.hourglass_bottom,
                                    color: Colors.orange,
                                  ),
                                  DashboardCard(
                                    title: loc.t('dashboard_total_commission'),
                                    value: formatCurrency(dashboard.totalCommission),
                                    icon: Icons.payments,
                                    color: Colors.purple,
                                  ),
                                  DashboardCard(
                                    title: loc.t('dashboard_recovery_rate'),
                                    value: '${dashboard.recoveryRate.toStringAsFixed(0)}%',
                                    icon: Icons.trending_up,
                                    color: Colors.green,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 24),

                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        loc.t('dashboard_month_summary'),
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                      ),
                                      const SizedBox(height: 12),
                                      _statRow(loc.t('dashboard_sales_word'), formatCurrency(dashboard.currentMonth.totalAmount)),
                                      _statRow(loc.t('sale_detail_commission'), formatCurrency(dashboard.currentMonth.commission)),
                                      _statRow(loc.t('dashboard_recovery_word'), formatCurrency(dashboard.currentMonth.paid)),
                                      _statRow(loc.t('dashboard_new_customers'), '${dashboard.newCustomersThisMonth}'),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),

                              Card(
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        loc.t('dashboard_6month_sales'),
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                      ),
                                      const SizedBox(height: 16),
                                      SimpleBarChart(
                                        labels: dashboard.monthlySalesChart.labels,
                                        values: dashboard.monthlySalesChart.data,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 24),

                              Text(
                                loc.t('dashboard_quick_actions'),
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 16),
                              GridView.count(
                                crossAxisCount: 3,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                children: [
                                  _buildActionCard(context, loc.t('drawer_new_sale'), Icons.add_shopping_cart, Colors.blue, () {
                                    context.read<SaleProvider>().startNewSale();
                                    Navigator.pushNamed(context, '/create-sale');
                                  }),
                                  _buildActionCard(context, loc.t('drawer_payments'), Icons.account_balance_wallet, Colors.red,
                                      () => Navigator.pushNamed(context, '/payments')),
                                  _buildActionCard(context, loc.t('drawer_customers'), Icons.people, Colors.green,
                                      () => Navigator.pushNamed(context, '/customers')),
                                  _buildActionCard(context, loc.t('drawer_products'), Icons.inventory, Colors.orange,
                                      () => Navigator.pushNamed(context, '/products')),
                                  _buildActionCard(context, loc.t('drawer_sales_history'), Icons.history, Colors.purple,
                                      () => Navigator.pushNamed(context, '/sales')),
                                  _buildActionCard(context, loc.t('drawer_commissions'), Icons.payments, Colors.teal,
                                      () => Navigator.pushNamed(context, '/commissions')),
                                  _buildActionCard(context, loc.t('drawer_reports'), Icons.bar_chart, Colors.indigo,
                                      () => Navigator.pushNamed(context, '/reports')),
                                  _buildActionCard(context, loc.t('drawer_golden_club'), Icons.workspace_premium, Colors.amber,
                                      () => Navigator.pushNamed(context, '/golden-club')),
                                  _buildActionCard(context, loc.t('drawer_profile'), Icons.person, Colors.brown,
                                      () => Navigator.pushNamed(context, '/profile')),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
      ),
    );
  }

  Widget _statRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade600)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildActionCard(
    BuildContext context,
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: color.withValues(alpha: 0.1),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 32, color: color),
              const SizedBox(height: 8),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
