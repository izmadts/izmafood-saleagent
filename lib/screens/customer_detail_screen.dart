import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/customer_provider.dart';
import '../utils/formatters.dart';
import '../widgets/state_views.dart';
import '../widgets/status_badge.dart';
import '../providers/locale_provider.dart';
import 'customer_form_screen.dart';

class CustomerDetailScreen extends StatefulWidget {
  final int customerId;

  const CustomerDetailScreen({super.key, required this.customerId});

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CustomerProvider>().getCustomerDetail(widget.customerId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final customerProvider = context.watch<CustomerProvider>();
    final loc = context.watch<LocaleProvider>();
    final customer = customerProvider.currentCustomer;

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.t('customer_detail_title')),
        actions: [
          if (customer != null)
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () async {
                final saved = await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => CustomerFormScreen(customer: customer)),
                );
                if (!context.mounted) return;
                if (saved == true) {
                  context.read<CustomerProvider>().getCustomerDetail(widget.customerId);
                }
              },
            ),
        ],
      ),
      body: customerProvider.isLoadingDetail && customer == null
          ? const Center(child: CircularProgressIndicator())
          : customer == null
              ? ErrorStateView(
                  message: customerProvider.detailError ?? loc.t('customer_detail_not_found'),
                  onRetry: () => customerProvider.getCustomerDetail(widget.customerId),
                )
              : RefreshIndicator(
                  onRefresh: () => customerProvider.getCustomerDetail(widget.customerId),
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
                                      Expanded(
                                        child: Text(
                                          customer.name,
                                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      if (!customer.isActive)
                                        StatusBadge(status: 'inactive', label: loc.t('customer_detail_inactive')),
                                    ],
                                  ),
                                  if (customer.code.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text('${loc.t('products_code_prefix')}: ${customer.code}', style: TextStyle(color: Colors.grey.shade600)),
                                  ],
                                  const SizedBox(height: 4),
                                  Text(
                                    customer.customerGroup?.name ?? loc.t('customer_detail_no_group'),
                                    style: TextStyle(color: Colors.grey.shade600),
                                  ),
                                  if ((customer.phone ?? '').isNotEmpty || (customer.mobile ?? '').isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      children: [
                                        const Icon(Icons.phone, size: 16, color: Colors.grey),
                                        const SizedBox(width: 6),
                                        Text(customer.phone ?? customer.mobile ?? ''),
                                      ],
                                    ),
                                  ],
                                  if ((customer.address ?? '').isNotEmpty || (customer.city ?? '').isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Icon(Icons.location_on, size: 16, color: Colors.grey),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            [
                                              if ((customer.address ?? '').isNotEmpty) customer.address!,
                                              if ((customer.city ?? '').isNotEmpty) customer.city!,
                                            ].join(loc.isEnglish ? ', ' : '، '),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),

                          Row(
                            children: [
                              Expanded(
                                child: _statCard(
                                  loc.t('customer_detail_balance'),
                                  formatCurrency(customer.balance),
                                  customer.balance > 0 ? Colors.red : Colors.green,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _statCard(loc.t('customer_detail_orders'), '${customer.orderCount}', Colors.blue),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _statCard(
                                  loc.t('drawer_golden_club'),
                                  customer.membershipLevel ?? '-',
                                  Colors.amber.shade700,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _statCard(loc.t('customer_detail_points'), '${customer.loyaltyPoints}', Colors.purple),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),

                          Text(loc.t('customer_detail_recent_sales'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 8),
                          if (customer.recentSales.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: Center(
                                child: Text(loc.t('customer_detail_no_sales'), style: TextStyle(color: Colors.grey.shade600)),
                              ),
                            )
                          else
                            ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: customer.recentSales.length,
                              itemBuilder: (context, index) {
                                final sale = customer.recentSales[index];
                                return Card(
                                  child: ListTile(
                                    isThreeLine: true, // room for the price + status badge column
                                    title: Text(sale.invoiceNo),
                                    subtitle: Text(formatDate(sale.saleDate)),
                                    trailing: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          formatCurrency(sale.totalAmount),
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                        ),
                                        const SizedBox(height: 4),
                                        StatusBadge(status: sale.status, label: sale.statusLabel),
                                      ],
                                    ),
                                    onTap: () => Navigator.pushNamed(context, '/sale-detail', arguments: sale.id),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
    );
  }

  Widget _statCard(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
        ],
      ),
    );
  }
}
