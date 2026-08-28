import 'package:flutter/material.dart';
import '../models/customer_model.dart';
import '../models/paginated.dart';
import '../services/api_client.dart';
import '../services/api_service.dart';

class CustomerProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  List<Customer> _customers = [];
  List<CustomerGroup> _groups = [];
  PageMeta _meta = PageMeta();
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _error;
  String _searchQuery = '';

  Customer? _currentCustomer;
  bool _isLoadingDetail = false;
  String? _detailError;

  List<Customer> get customers => _customers;
  List<CustomerGroup> get groups => _groups;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _meta.hasMore;
  String? get error => _error;

  Customer? get currentCustomer => _currentCustomer;
  bool get isLoadingDetail => _isLoadingDetail;
  String? get detailError => _detailError;

  Future<void> getCustomers({int page = 1, String search = ''}) async {
    _isLoading = true;
    _error = null;
    _searchQuery = search;
    notifyListeners();

    try {
      final result = await _apiService.getCustomers(page: page, search: search);
      _customers = result.items;
      _meta = result.meta;
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Could not load customers: $e';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (!hasMore || _isLoadingMore) return;
    _isLoadingMore = true;
    notifyListeners();

    try {
      final result = await _apiService.getCustomers(page: _meta.currentPage + 1, search: _searchQuery);
      _customers = [..._customers, ...result.items];
      _meta = result.meta;
    } catch (_) {
      // Silently keep the existing list; the user can pull-to-refresh.
    }

    _isLoadingMore = false;
    notifyListeners();
  }

  Future<void> loadGroups() async {
    try {
      _groups = await _apiService.getCustomerGroups();
      notifyListeners();
    } catch (_) {
      // Non-critical - forms fall back to "no group selected".
    }
  }

  Future<bool> createCustomer(Customer customer, {int? customerGroupId}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _apiService.createCustomer(customer, customerGroupId: customerGroupId);
      await getCustomers(search: _searchQuery);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (e) {
      _error = 'Could not create customer: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateCustomer(int id, Customer customer, {int? customerGroupId}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      await _apiService.updateCustomer(id, customer, customerGroupId: customerGroupId);
      await getCustomers(search: _searchQuery);
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      return false;
    } catch (e) {
      _error = 'Could not update customer: $e';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> deleteCustomer(int id) async {
    _error = null;
    try {
      await _apiService.deleteCustomer(id);
      _customers = _customers.where((c) => c.id != id).toList();
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _error = e.message;
      notifyListeners();
      return false;
    } catch (e) {
      _error = 'Could not delete customer: $e';
      notifyListeners();
      return false;
    }
  }

  Future<void> searchCustomers(String query) => getCustomers(page: 1, search: query);

  Future<void> refresh() => getCustomers(page: 1, search: _searchQuery);

  Future<void> getCustomerDetail(int id) async {
    _isLoadingDetail = true;
    _detailError = null;
    notifyListeners();

    try {
      _currentCustomer = await _apiService.getCustomer(id);
    } on ApiException catch (e) {
      _detailError = e.message;
    } catch (e) {
      _detailError = 'Could not load customer: $e';
    }

    _isLoadingDetail = false;
    notifyListeners();
  }
}
