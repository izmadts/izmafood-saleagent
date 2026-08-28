import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/customer_model.dart';
import '../providers/golden_club_provider.dart';
import '../utils/formatters.dart';
import '../widgets/app_drawer.dart';
import '../widgets/dashboard_card.dart';
import '../widgets/state_views.dart';
import '../widgets/searchable_picker.dart';
import '../providers/locale_provider.dart';

class GoldenClubScreen extends StatefulWidget {
  const GoldenClubScreen({super.key});

  @override
  State<GoldenClubScreen> createState() => _GoldenClubScreenState();
}

class _GoldenClubScreenState extends State<GoldenClubScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<GoldenClubProvider>().load();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _showRedeemDialog(BuildContext context, dynamic reward) async {
    final loc = context.read<LocaleProvider>();
    final provider = context.read<GoldenClubProvider>();
    Customer? selectedCustomer;
    String? dialogError;

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text('${loc.t('golden_club_redeem_prefix')}: ${reward.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${loc.t('golden_club_points_required_prefix')}: ${reward.pointsRequired}', style: const TextStyle(color: Colors.grey)),
              const SizedBox(height: 16),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () async {
                  final picked = await showSearchablePicker<Customer>(
                    context: dialogContext,
                    title: loc.t('create_sale_select_customer'),
                    hintText: loc.t('create_sale_search_customer_hint'),
                    listenable: provider,
                    onSearch: (query) => provider.searchCustomers(query),
                    currentItems: () => provider.customers,
                    isLoading: () => provider.isLoadingCustomers,
                    itemLabel: (c) => c.name,
                    itemSubtitle: (c) => '${c.loyaltyPoints} ${loc.t('golden_club_points_suffix')}',
                  );
                  if (picked != null) {
                    setDialogState(() => selectedCustomer = picked);
                    provider.searchCustomers('');
                  }
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.person_search, color: Colors.grey.shade600, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          selectedCustomer == null
                              ? loc.t('create_sale_select_customer')
                              : '${selectedCustomer!.name} (${selectedCustomer!.loyaltyPoints} ${loc.t('golden_club_points_suffix')})',
                          style: TextStyle(color: selectedCustomer == null ? Colors.grey.shade600 : null),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Icon(Icons.arrow_drop_down, color: Colors.grey.shade600),
                    ],
                  ),
                ),
              ),
              if (dialogError != null) ...[
                const SizedBox(height: 8),
                Text(dialogError!, style: const TextStyle(color: Colors.red, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(loc.t('common_cancel'))),
            ElevatedButton(
              onPressed: provider.isRedeeming
                  ? null
                  : () async {
                      if (selectedCustomer == null) {
                        setDialogState(() => dialogError = loc.t('create_sale_select_customer'));
                        return;
                      }
                      final message = await provider.redeemReward(reward.id, customerId: selectedCustomer!.id);
                      if (message != null && dialogContext.mounted) {
                        Navigator.pop(dialogContext);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(message)));
                        }
                      } else {
                        setDialogState(() => dialogError = provider.error);
                      }
                    },
              child: Text(loc.t('golden_club_redeem_button')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    return Scaffold(
      appBar: AppBar(
        title: Text(loc.t('drawer_golden_club')),
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(text: loc.t('golden_club_tab_overview')),
            Tab(text: loc.t('drawer_customers')),
            Tab(text: loc.t('golden_club_tab_rewards')),
          ],
        ),
      ),
      drawer: const AppDrawer(currentRoute: '/golden-club'),
      body: Consumer<GoldenClubProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading && provider.dashboard == null) {
            return const Center(child: CircularProgressIndicator());
          }
          if (provider.error != null && provider.dashboard == null) {
            return ErrorStateView(message: provider.error!, onRetry: () => provider.refresh());
          }

          return TabBarView(
            controller: _tabController,
            children: [
              _buildDashboardTab(provider, loc),
              _buildCustomersTab(provider, loc),
              _buildRewardsTab(provider, loc),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDashboardTab(GoldenClubProvider provider, LocaleProvider loc) {
    final dashboard = provider.dashboard;
    if (dashboard == null) return EmptyStateView(icon: Icons.workspace_premium, message: loc.t('dashboard_no_data'));

    return RefreshIndicator(
      onRefresh: () => provider.refresh(),
      child: GridView.count(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        padding: const EdgeInsets.all(16),
        children: [
          DashboardCard(
              title: loc.t('golden_club_total_customers'), value: '${dashboard.totalCustomers}', icon: Icons.people, color: Colors.blue),
          DashboardCard(
              title: loc.t('golden_club_verified'), value: '${dashboard.verified}', icon: Icons.verified, color: Colors.green),
          DashboardCard(
              title: loc.t('golden_club_pending_verification'),
              value: '${dashboard.pendingVerification}',
              icon: Icons.pending,
              color: Colors.orange),
          DashboardCard(
              title: loc.t('golden_club_total_points'), value: '${dashboard.totalPointsIssued}', icon: Icons.stars, color: Colors.purple),
          DashboardCard(title: loc.t('golden_club_silver'), value: '${dashboard.silver}', icon: Icons.workspace_premium, color: Colors.grey),
          DashboardCard(
              title: loc.t('golden_club_gold'), value: '${dashboard.gold}', icon: Icons.workspace_premium, color: Colors.amber),
          DashboardCard(
              title: loc.t('golden_club_platinum'), value: '${dashboard.platinum}', icon: Icons.workspace_premium, color: Colors.blueGrey),
          DashboardCard(
              title: loc.t('golden_club_lucky_draw_entries'),
              value: '${dashboard.totalLuckyDrawEntries}',
              icon: Icons.casino,
              color: Colors.teal),
        ],
      ),
    );
  }

  Widget _buildCustomersTab(GoldenClubProvider provider, LocaleProvider loc) {
    if (provider.customers.isEmpty) {
      return EmptyStateView(icon: Icons.people_outline, message: loc.t('golden_club_no_customers'));
    }
    return RefreshIndicator(
      onRefresh: () => provider.refresh(),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: provider.customers.length,
        itemBuilder: (context, index) {
          final customer = provider.customers[index];
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: _tierColor(customer.membershipLevel),
                child: Text(
                  customer.name.isNotEmpty ? customer.name[0].toUpperCase() : '?',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              title: Text(customer.name),
              subtitle: Text('${customer.membershipLevel ?? '-'} • ${customer.loyaltyPoints} ${loc.t('golden_club_points_suffix')}'),
              trailing: Text(formatCurrency(customer.balance)),
            ),
          );
        },
      ),
    );
  }

  Widget _buildRewardsTab(GoldenClubProvider provider, LocaleProvider loc) {
    if (provider.rewards.isEmpty) {
      return EmptyStateView(icon: Icons.card_giftcard, message: loc.t('golden_club_no_rewards'));
    }
    return RefreshIndicator(
      onRefresh: () => provider.refresh(),
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: provider.rewards.length,
        itemBuilder: (context, index) {
          final reward = provider.rewards[index];
          return Card(
            child: ListTile(
              leading: Icon(
                reward.isInstantDelivery ? Icons.casino : Icons.card_giftcard,
                color: Colors.amber,
              ),
              title: Text(reward.name),
              subtitle: Text(
                reward.isInstantDelivery
                    ? '${reward.pointsRequired} ${loc.t('golden_club_points_suffix')} • ${loc.t('golden_club_instant_redeem_suffix')}'
                    : (reward.description ?? '${reward.pointsRequired} ${loc.t('golden_club_points_suffix')}'),
              ),
              trailing: ElevatedButton(
                onPressed: (reward.inStock && provider.customers.isNotEmpty)
                    ? () => _showRedeemDialog(context, reward)
                    : null,
                child: Text(loc.t('golden_club_redeem_button')),
              ),
            ),
          );
        },
      ),
    );
  }

  Color _tierColor(String? level) {
    switch (level?.toLowerCase()) {
      case 'gold':
        return Colors.amber.shade700;
      case 'platinum':
        return Colors.blueGrey;
      default:
        return Colors.grey.shade500;
    }
  }
}
