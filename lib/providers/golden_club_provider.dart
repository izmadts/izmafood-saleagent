import 'package:flutter/material.dart';
import '../models/customer_model.dart';
import '../models/golden_club_model.dart';
import '../models/paginated.dart';
import '../services/api_client.dart';
import '../services/api_service.dart';

class GoldenClubProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  GoldenClubDashboard? _dashboard;
  List<Customer> _customers = [];
  PageMeta _customersMeta = PageMeta();
  List<Reward> _rewards = [];
  bool _isLoading = false;
  bool _isLoadingCustomers = false;
  bool _isRedeeming = false;
  String? _error;
  String _customersSearchQuery = '';

  GoldenClubDashboard? get dashboard => _dashboard;
  List<Customer> get customers => _customers;
  bool get hasMoreCustomers => _customersMeta.hasMore;
  List<Reward> get rewards => _rewards;
  bool get isLoading => _isLoading;
  bool get isLoadingCustomers => _isLoadingCustomers;
  bool get isRedeeming => _isRedeeming;
  String? get error => _error;

  Future<void> load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _apiService.getGoldenClubDashboard(),
        _apiService.getGoldenClubCustomers(),
        _apiService.getGoldenClubRewards(),
      ]);
      _dashboard = results[0] as GoldenClubDashboard;
      final customersPage = results[1] as Paginated<Customer>;
      _customers = customersPage.items;
      _customersMeta = customersPage.meta;
      _rewards = results[2] as List<Reward>;
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Could not load Golden Club data: $e';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadMoreCustomers() async {
    if (!hasMoreCustomers) return;
    try {
      final result = await _apiService.getGoldenClubCustomers(
        page: _customersMeta.currentPage + 1,
        search: _customersSearchQuery,
      );
      _customers = [..._customers, ...result.items];
      _customersMeta = result.meta;
      notifyListeners();
    } catch (_) {
      // Keep existing list.
    }
  }

  /// Same "search-as-you-type against the server, replace the current
  /// page" pattern as CustomerProvider/ProductProvider - this list is
  /// paginated (30/page) same as those, so without this the reward-redeem
  /// picker could only ever reach whichever 30 loaded first.
  Future<void> searchCustomers(String query) async {
    _isLoadingCustomers = true;
    _customersSearchQuery = query;
    notifyListeners();

    try {
      final result = await _apiService.getGoldenClubCustomers(search: query);
      _customers = result.items;
      _customersMeta = result.meta;
    } catch (_) {
      // Keep existing list; the search box itself still reflects what was typed.
    }

    _isLoadingCustomers = false;
    notifyListeners();
  }

  /// Returns the server's own outcome message on success (varies by reward
  /// type - see ApiService.redeemReward), or null on failure (check [error]).
  Future<String?> redeemReward(int rewardId, {required int customerId}) async {
    _isRedeeming = true;
    _error = null;
    notifyListeners();

    try {
      return await _apiService.redeemReward(rewardId, customerId: customerId);
    } on ApiException catch (e) {
      _error = e.message;
      return null;
    } catch (e) {
      _error = 'Could not redeem reward: $e';
      return null;
    } finally {
      _isRedeeming = false;
      notifyListeners();
    }
  }

  Future<void> refresh() => load();
}
