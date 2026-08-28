import 'package:flutter/material.dart';
import '../models/dashboard_model.dart';
import '../services/api_client.dart';
import '../services/api_service.dart';

class DashboardProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  Dashboard? _dashboard;
  bool _isLoading = false;
  String? _error;

  Dashboard? get dashboard => _dashboard;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> getDashboard() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _dashboard = await _apiService.getDashboard();
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Could not load dashboard: $e';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> refresh() => getDashboard();
}
