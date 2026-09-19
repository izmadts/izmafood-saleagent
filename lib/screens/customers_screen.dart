import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/customer_model.dart';
import '../providers/customer_provider.dart';
import '../utils/formatters.dart';
import '../widgets/app_drawer.dart';
import '../widgets/state_views.dart';
import 'customer_detail_screen.dart';
import 'customer_form_screen.dart';
import '../providers/locale_provider.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CustomerProvider>().getCustomers();
    });
    _scrollController.addListener(() {
      if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
        context.read<CustomerProvider>().loadMore();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _openForm({Customer? customer}) async {
    final loc = context.read<LocaleProvider>();
    final saved = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => CustomerFormScreen(customer: customer)),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(loc.t('customers_saved'))));
    }
  }

  Future<void> _confirmDelete(int id, String name) async {
    final loc = context.read<LocaleProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(loc.t('customers_delete_confirm_title')),
        content: Text(loc.t('customers_delete_confirm_body').replaceAll('{name}', name)),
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
      final provider = context.read<CustomerProvider>();
      final success = await provider.deleteCustomer(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(success ? loc.t('customers_deleted') : (provider.error ?? loc.t('sale_detail_delete_failed')))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final customerProvider = context.watch<CustomerProvider>();
    final loc = context.watch<LocaleProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(loc.t('drawer_customers'))),
      drawer: const AppDrawer(currentRoute: '/customers'),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: loc.t('customers_search_hint'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          context.read<CustomerProvider>().getCustomers();
                        },
                      )
                    : null,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (value) {
                setState(() {});
                context.read<CustomerProvider>().searchCustomers(value);
              },
            ),
          ),
          Expanded(
            child: customerProvider.isLoading && customerProvider.customers.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : customerProvider.error != null && customerProvider.customers.isEmpty
                    ? ErrorStateView(
                        message: customerProvider.error!,
                        onRetry: () => customerProvider.refresh(),
                      )
                    : customerProvider.customers.isEmpty
                        ? EmptyStateView(icon: Icons.people_outline, message: loc.t('customers_none_found'))
                        : RefreshIndicator(
                            onRefresh: () => customerProvider.refresh(),
                            child: ListView.builder(
                              controller: _scrollController,
                              padding: const EdgeInsets.only(bottom: 88), // keep the last card clear of the FAB
                              itemCount: customerProvider.customers.length + (customerProvider.hasMore ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index >= customerProvider.customers.length) {
                                  return const Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Center(child: CircularProgressIndicator()),
                                  );
                                }
                                final customer = customerProvider.customers[index];
                                return Card(
                                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  child: ListTile(
                                    onTap: () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => CustomerDetailScreen(customerId: customer.id),
                                      ),
                                    ),
                                    leading: CircleAvatar(
                                      backgroundColor: Colors.blue.shade700,
                                      child: Text(
                                        customer.name.isNotEmpty ? customer.name[0].toUpperCase() : '?',
                                        style: const TextStyle(color: Colors.white),
                                      ),
                                    ),
                                    title: Text(customer.name),
                                    subtitle: Text(
                                      [
                                        if ((customer.phone ?? '').isNotEmpty) customer.phone!,
                                        customer.customerGroup?.name ?? loc.t('customer_detail_no_group'),
                                      ].join(' • '),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text('${loc.t('customer_detail_orders')}: ${customer.orderCount}', style: const TextStyle(fontSize: 12)),
                                            const SizedBox(height: 4),
                                            Text(
                                              formatCurrency(customer.balance),
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: customer.balance > 0 ? Colors.red : Colors.green,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ],
                                        ),
                                        PopupMenuButton<String>(
                                          onSelected: (value) {
                                            if (value == 'edit') {
                                              _openForm(customer: customer);
                                            } else if (value == 'delete') {
                                              _confirmDelete(customer.id, customer.name);
                                            }
                                          },
                                          itemBuilder: (context) => [
                                            PopupMenuItem(value: 'edit', child: Text(loc.t('common_edit'))),
                                            PopupMenuItem(value: 'delete', child: Text(loc.t('common_delete'))),
                                          ],
                                        ),
                                      ],
                                    ),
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
