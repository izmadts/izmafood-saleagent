import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/product_provider.dart';
import '../utils/formatters.dart';
import '../widgets/app_drawer.dart';
import '../widgets/state_views.dart';
import '../providers/locale_provider.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProductProvider>().getProducts();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = context.watch<ProductProvider>();
    final loc = context.watch<LocaleProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(loc.t('drawer_products'))),
      drawer: const AppDrawer(currentRoute: '/products'),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: loc.t('products_search_hint'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          context.read<ProductProvider>().getProducts();
                        },
                      )
                    : null,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onChanged: (value) {
                setState(() {});
                context.read<ProductProvider>().searchProducts(value);
              },
            ),
          ),
          Expanded(
            child: productProvider.isLoading && productProvider.products.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : productProvider.error != null && productProvider.products.isEmpty
                    ? ErrorStateView(message: productProvider.error!, onRetry: () => productProvider.refresh())
                    : productProvider.products.isEmpty
                        ? EmptyStateView(icon: Icons.inventory_2_outlined, message: loc.t('products_none_found'))
                        : RefreshIndicator(
                            onRefresh: () => productProvider.refresh(),
                            child: ListView.builder(
                              itemCount: productProvider.products.length,
                              itemBuilder: (context, index) {
                                final product = productProvider.products[index];
                                return Card(
                                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  child: Padding(
                                    padding: const EdgeInsets.all(12),
                                    child: Row(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 50,
                                          height: 50,
                                          decoration: BoxDecoration(
                                            color: Colors.orange.shade100,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: const Icon(Icons.inventory, color: Colors.orange),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(product.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${loc.t('products_code_prefix')}: ${product.code} • ${product.category}',
                                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                                              ),
                                              const SizedBox(height: 6),
                                              Wrap(
                                                spacing: 12,
                                                children: [
                                                  if (product.price != null)
                                                    Text(
                                                      formatCurrency(product.price!),
                                                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
                                                    )
                                                  else ...[
                                                    Text('${loc.t('products_retail_prefix')}: ${formatCurrency(product.salePrice)}',
                                                        style: const TextStyle(fontSize: 12)),
                                                    Text('${loc.t('products_wholesale_prefix')}: ${formatCurrency(product.wholesalePrice)}',
                                                        style: const TextStyle(fontSize: 12)),
                                                  ],
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        Column(
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              '${product.currentStock.toStringAsFixed(0)} ${product.unit}',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: product.inStock ? Colors.green : Colors.red,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              product.inStock ? loc.t('products_in_stock') : loc.t('products_out_of_stock'),
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: product.inStock ? Colors.green : Colors.red,
                                              ),
                                            ),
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
