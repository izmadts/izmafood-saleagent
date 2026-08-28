import 'package:flutter/material.dart';
import '../models/product_model.dart';
import '../services/api_client.dart';
import '../services/api_service.dart';

class ProductProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  List<Product> _products = [];
  bool _isLoading = false;
  String? _error;
  String _searchQuery = '';
  int? _customerId;

  List<Product> get products => _products;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> getProducts({String search = '', int? customerId}) async {
    _isLoading = true;
    _error = null;
    _searchQuery = search;
    _customerId = customerId;
    notifyListeners();

    try {
      _products = await _apiService.getProducts(search: search, customerId: customerId);
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Could not load products: $e';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> searchProducts(String query) => getProducts(search: query, customerId: _customerId);

  /// Re-fetches with `?customer_id=` so the server resolves each product's
  /// retail/wholesale price for that customer's group.
  Future<void> filterByCustomer(int? customerId) => getProducts(search: _searchQuery, customerId: customerId);

  Future<void> refresh() => getProducts(search: _searchQuery, customerId: _customerId);
}
