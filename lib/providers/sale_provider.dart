import 'package:flutter/material.dart';
import '../models/paginated.dart';
import '../models/sale_model.dart';
import '../services/api_client.dart';
import '../services/api_service.dart';

class SaleProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  // ---- List state ----
  List<Sale> _sales = [];
  PageMeta _meta = PageMeta();
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _error;
  String? _statusFilter;
  String? _fromDateFilter;
  String? _toDateFilter;

  // ---- Detail state ----
  Sale? _currentSale;
  bool _isLoadingDetail = false;

  // ---- Create/edit form state ----
  int? _editingSaleId;
  int? _selectedCustomerId;
  String? _selectedCustomerName;
  DateTime _saleDate = DateTime.now();
  String _paymentTerm = 'cash';
  // Always 'draft' now - the backend forces every agent-submitted sale to
  // draft regardless of what's sent (admin approval is required before it
  // posts stock/ledger), so this is no longer a real user choice.
  String _status = 'draft';
  double _discount = 0;
  String _discountType = 'fixed';
  double _tax = 0;
  double _shippingCost = 0;
  String _notes = '';
  double _amountReceived = 0;
  List<SaleItem> _saleItems = [];
  bool _isSubmitting = false;
  String? _formError;

  List<Sale> get sales => _sales;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _meta.hasMore;
  String? get error => _error;
  Map<String, dynamic>? get salesSummary => _meta.summary;

  Sale? get currentSale => _currentSale;
  bool get isLoadingDetail => _isLoadingDetail;

  bool get isEditing => _editingSaleId != null;
  int? get selectedCustomerId => _selectedCustomerId;
  String? get selectedCustomerName => _selectedCustomerName;
  DateTime get saleDate => _saleDate;
  String get paymentTerm => _paymentTerm;
  String get status => _status;
  double get discount => _discount;
  String get discountType => _discountType;
  double get tax => _tax;
  double get shippingCost => _shippingCost;
  String get notes => _notes;
  double get amountReceived => _amountReceived;
  List<SaleItem> get saleItems => _saleItems;
  bool get isSubmitting => _isSubmitting;
  String? get formError => _formError;

  // ============ LIST ============

  Future<void> getSales({int page = 1, String? status, String? fromDate, String? toDate}) async {
    _isLoading = true;
    _error = null;
    _statusFilter = status;
    _fromDateFilter = fromDate;
    _toDateFilter = toDate;
    notifyListeners();

    try {
      final result = await _apiService.getSales(page: page, status: status, fromDate: fromDate, toDate: toDate);
      _sales = result.items;
      _meta = result.meta;
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Could not load sales: $e';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (!hasMore || _isLoadingMore) return;
    _isLoadingMore = true;
    notifyListeners();

    try {
      final result = await _apiService.getSales(
        page: _meta.currentPage + 1,
        status: _statusFilter,
        fromDate: _fromDateFilter,
        toDate: _toDateFilter,
      );
      _sales = [..._sales, ...result.items];
      _meta = result.meta;
    } catch (_) {
      // Keep what we have; user can pull-to-refresh.
    }

    _isLoadingMore = false;
    notifyListeners();
  }

  Future<void> refresh() => getSales(status: _statusFilter, fromDate: _fromDateFilter, toDate: _toDateFilter);

  // ============ DETAIL ============

  Future<void> getSaleDetail(int saleId) async {
    _isLoadingDetail = true;
    _error = null;
    notifyListeners();

    try {
      _currentSale = await _apiService.getSaleDetail(saleId);
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Could not load sale: $e';
    }

    _isLoadingDetail = false;
    notifyListeners();
  }

  Future<bool> deleteSale(int saleId) async {
    try {
      await _apiService.deleteSale(saleId);
      _sales = _sales.where((s) => s.id != saleId).toList();
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _error = 'Could not delete sale: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> addPayment({
    required int saleId,
    required double amount,
    required DateTime paymentDate,
    required String paymentMethod,
    String? referenceNo,
    String? notes,
  }) async {
    _formError = null;
    try {
      await _apiService.addPayment(
        saleId,
        amount: amount,
        paymentDate: _formatDate(paymentDate),
        paymentMethod: paymentMethod,
        referenceNo: referenceNo,
        notes: notes,
      );
      await getSaleDetail(saleId);
      return true;
    } on ApiException catch (e) {
      _formError = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _formError = 'Could not record payment: $e';
      notifyListeners();
      return false;
    }
  }

  // ============ CREATE / EDIT FORM ============

  void startNewSale() {
    _editingSaleId = null;
    _selectedCustomerId = null;
    _selectedCustomerName = null;
    _saleDate = DateTime.now();
    _paymentTerm = 'cash';
    _status = 'draft';
    _discount = 0;
    _discountType = 'fixed';
    _tax = 0;
    _shippingCost = 0;
    _notes = '';
    _amountReceived = 0;
    _saleItems = [];
    _formError = null;
    notifyListeners();
  }

  void startEditSale(Sale sale) {
    _editingSaleId = sale.id;
    _selectedCustomerId = sale.customer?.id;
    _selectedCustomerName = sale.customer?.name;
    _saleDate = DateTime.tryParse(sale.saleDate) ?? DateTime.now();
    _paymentTerm = sale.paymentTerm;
    _status = sale.status;
    _discount = sale.discount;
    _discountType = sale.discountType;
    _tax = sale.tax;
    _shippingCost = sale.shippingCost;
    _notes = sale.notes ?? '';
    _amountReceived = 0;
    _saleItems = List.of(sale.items);
    _formError = null;
    notifyListeners();
  }

  void setCustomer(int? customerId, {String? customerName}) {
    _selectedCustomerId = customerId;
    _selectedCustomerName = customerName;
    notifyListeners();
  }

  void setSaleDate(DateTime date) {
    _saleDate = date;
    notifyListeners();
  }

  void setPaymentTerm(String term) {
    _paymentTerm = term;
    notifyListeners();
  }

  void setDiscount(double discount) {
    _discount = discount;
    notifyListeners();
  }

  void setDiscountType(String type) {
    _discountType = type;
    notifyListeners();
  }

  void setTax(double tax) {
    _tax = tax;
    notifyListeners();
  }

  void setShippingCost(double cost) {
    _shippingCost = cost;
    notifyListeners();
  }

  void setNotes(String notes) {
    _notes = notes;
    notifyListeners();
  }

  void setAmountReceived(double amount) {
    _amountReceived = amount;
    notifyListeners();
  }

  void addSaleItem(SaleItem item) {
    _saleItems.add(item);
    notifyListeners();
  }

  void removeSaleItem(int index) {
    if (index >= 0 && index < _saleItems.length) {
      _saleItems.removeAt(index);
      notifyListeners();
    }
  }

  double get itemsSubtotal => _saleItems.fold(0, (sum, item) => sum + item.computedTotal);

  double get estimatedTotal {
    final discountAmount = _discountType == 'percentage' ? itemsSubtotal * (_discount / 100) : _discount;
    return itemsSubtotal - discountAmount + _tax + _shippingCost;
  }

  Future<bool> submitSale() async {
    if (_selectedCustomerId == null) {
      _formError = 'Please select a customer.';
      notifyListeners();
      return false;
    }
    if (_saleItems.isEmpty) {
      _formError = 'Please add at least one product.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _formError = null;
    notifyListeners();

    final sale = Sale(
      id: _editingSaleId ?? 0,
      invoiceNo: '',
      saleDate: _formatDate(_saleDate),
      paymentTerm: _paymentTerm,
      status: _status,
      discount: _discount,
      discountType: _discountType,
      tax: _tax,
      shippingCost: _shippingCost,
      notes: _notes,
      items: _saleItems,
    );

    try {
      if (_editingSaleId != null) {
        _currentSale = await _apiService.updateSale(_editingSaleId!, sale, customerId: _selectedCustomerId!);
      } else {
        _currentSale = await _apiService.createSale(
          sale,
          customerId: _selectedCustomerId!,
          amountReceived: _amountReceived,
        );
      }
      return true;
    } on ApiException catch (e) {
      _formError = e.message;
      return false;
    } catch (e) {
      _formError = 'Could not save sale: $e';
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  String _formatDate(DateTime date) {
    return '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  void clearFormError() {
    _formError = null;
    notifyListeners();
  }
}
