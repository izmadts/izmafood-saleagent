import 'package:flutter/material.dart';
import '../models/commission_model.dart';
import '../models/paginated.dart';
import '../services/api_client.dart';
import '../services/api_service.dart';

class CommissionProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  List<Commission> _commissions = [];
  PageMeta _meta = PageMeta();
  CommissionSummary? _summary;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _error;
  String? _typeFilter;
  String? _statusFilter;

  List<Commission> get commissions => _commissions;
  CommissionSummary? get summary => _summary;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _meta.hasMore;
  String? get error => _error;

  Future<void> load({String? type, String? status}) async {
    _isLoading = true;
    _error = null;
    _typeFilter = type;
    _statusFilter = status;
    notifyListeners();

    try {
      final results = await Future.wait([
        _apiService.getCommissions(type: type, status: status),
        _apiService.getCommissionSummary(),
      ]);
      final list = results[0] as Paginated<Commission>;
      _commissions = list.items;
      _meta = list.meta;
      _summary = results[1] as CommissionSummary;
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Could not load commissions: $e';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadMore() async {
    if (!hasMore || _isLoadingMore) return;
    _isLoadingMore = true;
    notifyListeners();

    try {
      final result = await _apiService.getCommissions(
        page: _meta.currentPage + 1,
        type: _typeFilter,
        status: _statusFilter,
      );
      _commissions = [..._commissions, ...result.items];
      _meta = result.meta;
    } catch (_) {
      // Keep existing list.
    }

    _isLoadingMore = false;
    notifyListeners();
  }

  Future<void> refresh() => load(type: _typeFilter, status: _statusFilter);
}
