import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/commission_provider.dart';
import '../utils/formatters.dart';
import '../widgets/app_drawer.dart';
import '../widgets/dashboard_card.dart';
import '../widgets/state_views.dart';
import '../providers/locale_provider.dart';

class CommissionsScreen extends StatefulWidget {
  const CommissionsScreen({super.key});

  @override
  State<CommissionsScreen> createState() => _CommissionsScreenState();
}

class _CommissionsScreenState extends State<CommissionsScreen> {
  final _scrollController = ScrollController();
  String? _statusFilter;

  Map<String?, String> _statuses(LocaleProvider loc) =>
      {null: loc.t('status_all'), 'unpaid': loc.t('commissions_status_unpaid'), 'paid': loc.t('status_paid')};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CommissionProvider>().load();
    });
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
        context.read<CommissionProvider>().loadMore();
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
    final provider = context.watch<CommissionProvider>();
    final loc = context.watch<LocaleProvider>();
    final summary = provider.summary;

    return Scaffold(
      appBar: AppBar(title: Text(loc.t('drawer_commissions'))),
      drawer: const AppDrawer(currentRoute: '/commissions'),
      body: provider.isLoading && provider.commissions.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : provider.error != null && provider.commissions.isEmpty
              ? ErrorStateView(message: provider.error!, onRetry: () => provider.refresh())
              : RefreshIndicator(
                  onRefresh: () => provider.refresh(),
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (summary != null) ...[
                        GridView.count(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          children: [
                            DashboardCard(
                              title: loc.t('commissions_total_earned'),
                              value: formatCurrency(summary.totalEarned),
                              icon: Icons.account_balance_wallet,
                              color: Colors.blue,
                            ),
                            DashboardCard(
                              title: loc.t('status_paid'),
                              value: formatCurrency(summary.totalPaid),
                              icon: Icons.check_circle,
                              color: Colors.green,
                            ),
                            DashboardCard(
                              title: loc.t('sale_detail_due'),
                              value: formatCurrency(summary.totalDue),
                              icon: Icons.hourglass_bottom,
                              color: Colors.orange,
                            ),
                            DashboardCard(
                              title: loc.t('commissions_this_month'),
                              value: formatCurrency(summary.monthEarned),
                              icon: Icons.calendar_month,
                              color: Colors.purple,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                      ],
                      SizedBox(
                        height: 40,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: _statuses(loc).entries.map((entry) {
                            final selected = _statusFilter == entry.key;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(entry.value),
                                selected: selected,
                                onSelected: (_) {
                                  setState(() => _statusFilter = entry.key);
                                  context.read<CommissionProvider>().load(status: entry.key);
                                },
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (provider.commissions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 40),
                          child: EmptyStateView(icon: Icons.payments_outlined, message: loc.t('commissions_none_found')),
                        )
                      else
                        ...provider.commissions.map((c) => Card(
                              child: ListTile(
                                leading: Icon(
                                  c.isPaid ? Icons.check_circle : Icons.hourglass_bottom,
                                  color: c.isPaid ? Colors.green : Colors.orange,
                                ),
                                title: Text(formatCurrency(c.amount)),
                                subtitle: Text(
                                  '${c.description ?? c.referenceType}\n${formatDate(c.createdAt)}',
                                ),
                                isThreeLine: true,
                                trailing: Text(
                                  c.isPaid ? loc.t('status_paid') : '${loc.t('sale_detail_due')}: ${formatCurrency(c.dueAmount)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: c.isPaid ? Colors.green : Colors.orange,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            )),
                      if (provider.isLoadingMore)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                    ],
                  ),
                ),
    );
  }
}
