import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/sale_provider.dart';
import '../providers/customer_provider.dart';
import '../providers/product_provider.dart';
import '../models/sale_model.dart';
import '../models/product_model.dart';
import '../models/customer_model.dart';
import '../utils/formatters.dart';
import '../widgets/searchable_picker.dart';
import '../providers/locale_provider.dart';

class CreateSaleScreen extends StatefulWidget {
  const CreateSaleScreen({super.key});

  @override
  State<CreateSaleScreen> createState() => _CreateSaleScreenState();
}

class _CreateSaleScreenState extends State<CreateSaleScreen> {
  final _discountController = TextEditingController();
  final _taxController = TextEditingController();
  final _shippingController = TextEditingController();
  final _notesController = TextEditingController();
  final _amountReceivedController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final saleProvider = context.read<SaleProvider>();
      context.read<CustomerProvider>().getCustomers();
      context.read<ProductProvider>().getProducts(customerId: saleProvider.selectedCustomerId);
      _discountController.text = saleProvider.discount == 0 ? '' : saleProvider.discount.toString();
      _taxController.text = saleProvider.tax == 0 ? '' : saleProvider.tax.toString();
      _shippingController.text = saleProvider.shippingCost == 0 ? '' : saleProvider.shippingCost.toString();
      _notesController.text = saleProvider.notes;
      _amountReceivedController.text = saleProvider.amountReceived == 0 ? '' : saleProvider.amountReceived.toString();
    });
  }

  @override
  void dispose() {
    _discountController.dispose();
    _taxController.dispose();
    _shippingController.dispose();
    _notesController.dispose();
    _amountReceivedController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _pickDate(SaleProvider saleProvider) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: saleProvider.saleDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) saleProvider.setSaleDate(picked);
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    return Scaffold(
      appBar: AppBar(
        title: Consumer<SaleProvider>(
          builder: (context, sp, _) => Text(sp.isEditing ? loc.t('create_sale_edit_title') : loc.t('create_sale_new_title')),
        ),
      ),
      body: Consumer3<SaleProvider, CustomerProvider, ProductProvider>(
        builder: (context, saleProvider, customerProvider, productProvider, _) {
          return SingleChildScrollView(
            controller: _scrollController,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (saleProvider.formError != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Text(saleProvider.formError!, style: TextStyle(color: Colors.red.shade700)),
                    ),

                  Text(loc.t('create_sale_select_customer'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 8),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () async {
                      final picked = await showSearchablePicker<Customer>(
                        context: context,
                        title: loc.t('create_sale_select_customer'),
                        hintText: loc.t('create_sale_search_customer_hint'),
                        listenable: customerProvider,
                        onSearch: (query) => customerProvider.searchCustomers(query),
                        currentItems: () => customerProvider.customers,
                        isLoading: () => customerProvider.isLoading,
                        itemLabel: (c) => c.name,
                        itemSubtitle: (c) => c.phone ?? c.code,
                        onClear: () {},
                      );
                      if (picked != null) {
                        saleProvider.setCustomer(picked.id, customerName: picked.name);
                        productProvider.filterByCustomer(picked.id);
                        // The sheet's own search narrowed the list down to
                        // just the picked customer's matches - restore the
                        // full first page so it isn't still filtered next
                        // time this picker opens.
                        customerProvider.searchCustomers('');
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
                              saleProvider.selectedCustomerName ?? loc.t('create_sale_select_customer'),
                              style: TextStyle(
                                color: saleProvider.selectedCustomerName == null ? Colors.grey.shade600 : null,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Icon(Icons.arrow_drop_down, color: Colors.grey.shade600),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickDate(saleProvider),
                          icon: const Icon(Icons.calendar_today, size: 18),
                          label: Text(apiDate(saleProvider.saleDate)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: saleProvider.paymentTerm,
                          decoration: InputDecoration(
                            labelText: loc.t('create_sale_payment_term_label'),
                            border: const OutlineInputBorder(),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          items: [
                            DropdownMenuItem(value: 'cash', child: Text(loc.t('create_sale_cash'))),
                            DropdownMenuItem(value: 'credit', child: Text(loc.t('create_sale_credit'))),
                          ],
                          onChanged: (v) {
                            if (v != null) saleProvider.setPaymentTerm(v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Status is no longer a real choice here - every submission
                  // is stored as draft and waits for admin approval before it
                  // affects stock/ledger (whatever was picked here used to be
                  // sent to the server, but the server now ignores it and
                  // always stores 'draft' - Api\Agent\SaleController::store).
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.grey.shade400),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.hourglass_top, size: 18, color: Colors.grey),
                        const SizedBox(width: 8),
                        Text(loc.t('create_sale_pending_approval'), style: const TextStyle(color: Colors.black54)),
                      ],
                    ),
                  ),

                  // 'confirmed'/'paid'/'partial' aren't selectable here at
                  // all any more - only an admin can move a sale off draft.
                  // Entering an amount below is still recorded (as a pending
                  // payment awaiting the same admin approval), it just no
                  // longer takes effect immediately.
                  if (!saleProvider.isEditing) ...[
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _amountReceivedController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(
                              labelText: loc.t('create_sale_amount_received_label'),
                              helperText: loc.t('create_sale_amount_received_helper'),
                              border: const OutlineInputBorder(),
                            ),
                            onChanged: (v) => saleProvider.setAmountReceived(double.tryParse(v) ?? 0),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: OutlinedButton(
                            onPressed: () {
                              final total = saleProvider.estimatedTotal;
                              _amountReceivedController.text = total.toString();
                              saleProvider.setAmountReceived(total);
                            },
                            child: Text(loc.t('create_sale_full_amount')),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 24),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(loc.t('create_sale_add_products_label'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ElevatedButton.icon(
                        onPressed: productProvider.products.isEmpty
                            ? null
                            : () => _showAddProductDialog(context, productProvider, saleProvider),
                        icon: const Icon(Icons.add),
                        label: Text(loc.t('create_sale_add_button')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  if (saleProvider.saleItems.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(loc.t('create_sale_no_products_added'), style: TextStyle(color: Colors.grey.shade600)),
                      ),
                    )
                  else
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: saleProvider.saleItems.length,
                      itemBuilder: (context, index) {
                        final item = saleProvider.saleItems[index];
                        return Card(
                          child: ListTile(
                            title: Text(item.productName),
                            subtitle: Text(
                              '${loc.t('create_sale_quantity_label')}: ${item.quantity} × ${formatCurrency(item.unitPrice)} = ${formatCurrency(item.computedTotal)}',
                            ),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => saleProvider.removeSaleItem(index),
                            ),
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 24),

                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: _discountController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(labelText: loc.t('create_sale_discount_label'), border: const OutlineInputBorder()),
                          onChanged: (v) => saleProvider.setDiscount(double.tryParse(v) ?? 0),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: saleProvider.discountType,
                          decoration: const InputDecoration(border: OutlineInputBorder()),
                          items: [
                            DropdownMenuItem(value: 'fixed', child: Text(loc.t('create_sale_discount_fixed'))),
                            DropdownMenuItem(value: 'percentage', child: Text(loc.t('create_sale_discount_percentage'))),
                          ],
                          onChanged: (v) {
                            if (v != null) saleProvider.setDiscountType(v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _taxController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(labelText: loc.t('create_sale_tax_label'), border: const OutlineInputBorder()),
                          onChanged: (v) => saleProvider.setTax(double.tryParse(v) ?? 0),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _shippingController,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(labelText: loc.t('create_sale_shipping_label'), border: const OutlineInputBorder()),
                          onChanged: (v) => saleProvider.setShippingCost(double.tryParse(v) ?? 0),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notesController,
                    decoration: InputDecoration(labelText: loc.t('create_sale_notes_label'), border: const OutlineInputBorder()),
                    maxLines: 2,
                    onChanged: saleProvider.setNotes,
                  ),
                  const SizedBox(height: 24),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(loc.t('create_sale_estimated_total_label'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        Text(
                          formatCurrency(saleProvider.estimatedTotal),
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.blue),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    loc.t('create_sale_final_amount_note'),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 24),

                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                      onPressed: saleProvider.isSubmitting
                          ? null
                          : () async {
                              final success = await saleProvider.submitSale();
                              if (!context.mounted) return;
                              if (success) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(loc.t('create_sale_success_message'))),
                                );
                                Navigator.pop(context, true);
                              } else if (_scrollController.hasClients) {
                                _scrollController.animateTo(
                                  0,
                                  duration: const Duration(milliseconds: 300),
                                  curve: Curves.easeOut,
                                );
                              }
                            },
                      child: saleProvider.isSubmitting
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(Colors.white)),
                            )
                          : Text(loc.t('create_sale_submit_button'), style: const TextStyle(fontSize: 16)),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showAddProductDialog(BuildContext context, ProductProvider productProvider, SaleProvider saleProvider) {
    final loc = context.read<LocaleProvider>();
    Product? selectedProduct;
    final quantityController = TextEditingController(text: '1');
    final priceController = TextEditingController();
    String? dialogError;

    showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(loc.t('create_sale_add_product_dialog_title')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () async {
                  final picked = await showSearchablePicker<Product>(
                    context: dialogContext,
                    title: loc.t('create_sale_select_product'),
                    hintText: loc.t('create_sale_search_product_hint'),
                    listenable: productProvider,
                    onSearch: (query) => productProvider.searchProducts(query),
                    currentItems: () => productProvider.products,
                    isLoading: () => productProvider.isLoading,
                    itemLabel: (p) => p.name,
                    itemSubtitle: (p) => '${p.code} · ${formatCurrency(p.effectivePrice)}',
                  );
                  if (picked != null) {
                    setDialogState(() {
                      selectedProduct = picked;
                      priceController.text = picked.effectivePrice.toString();
                      dialogError = null;
                    });
                    // Restore the unfiltered list for next time this
                    // picker opens, same reasoning as the customer picker.
                    productProvider.searchProducts('');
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
                      Icon(Icons.inventory_2_outlined, color: Colors.grey.shade600, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          selectedProduct == null
                              ? loc.t('create_sale_select_product')
                              : '${selectedProduct!.name} (${formatCurrency(selectedProduct!.effectivePrice)})',
                          style: TextStyle(color: selectedProduct == null ? Colors.grey.shade600 : null),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Icon(Icons.arrow_drop_down, color: Colors.grey.shade600),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: quantityController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: loc.t('create_sale_quantity_label'), border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: priceController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: loc.t('create_sale_unit_price_label'), border: const OutlineInputBorder()),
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
              onPressed: () {
                final quantity = double.tryParse(quantityController.text) ?? 0;
                final price = double.tryParse(priceController.text) ?? 0;
                if (selectedProduct == null) {
                  setDialogState(() => dialogError = loc.t('create_sale_select_product'));
                  return;
                }
                if (quantity <= 0) {
                  setDialogState(() => dialogError = loc.t('create_sale_valid_quantity_error'));
                  return;
                }

                saleProvider.addSaleItem(SaleItem(
                  productId: selectedProduct!.id,
                  productName: selectedProduct!.name,
                  quantity: quantity,
                  unitPrice: price,
                ));

                Navigator.pop(dialogContext);
              },
              child: Text(loc.t('create_sale_add_button')),
            ),
          ],
        ),
      ),
    );
  }
}
