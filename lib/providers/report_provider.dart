import 'package:flutter/material.dart';
import '../models/commission_model.dart';
import '../models/report_model.dart';
import '../models/sale_model.dart';
import '../services/api_client.dart';
import '../services/api_service.dart';

class ReportProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  ReportOverview? _overview;
  TargetReport? _targetReport;
  bool _isLoading = false;
  String? _error;

  List<Sale> _salesReport = [];
  SalesReportSummary? _salesReportSummary;
  bool _isLoadingSalesReport = false;

  List<Commission> _commissionReport = [];
  CommissionReportSummary? _commissionReportSummary;
  bool _isLoadingCommissionReport = false;

  ReportOverview? get overview => _overview;
  TargetReport? get targetReport => _targetReport;
  bool get isLoading => _isLoading;
  String? get error => _error;

  List<Sale> get salesReport => _salesReport;
  SalesReportSummary? get salesReportSummary => _salesReportSummary;
  bool get isLoadingSalesReport => _isLoadingSalesReport;

  List<Commission> get commissionReport => _commissionReport;
  CommissionReportSummary? get commissionReportSummary => _commissionReportSummary;
  bool get isLoadingCommissionReport => _isLoadingCommissionReport;

  Future<void> load({int? year}) async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _apiService.getReportOverview(),
        _apiService.getTargetReport(year: year),
      ]);
      _overview = results[0] as ReportOverview;
      _targetReport = results[1] as TargetReport;
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Could not load reports: $e';
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> loadSalesReport({String? fromDate, String? toDate, String? status}) async {
    _isLoadingSalesReport = true;
    notifyListeners();

    try {
      final result = await _apiService.getSalesReport(fromDate: fromDate, toDate: toDate, status: status);
      _salesReport = result.items;
      final summaryJson = result.meta.summary;
      _salesReportSummary = summaryJson != null ? SalesReportSummary.fromJson(summaryJson) : null;
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Could not load sales report: $e';
    }

    _isLoadingSalesReport = false;
    notifyListeners();
  }

  Future<void> loadCommissionReport({String? fromDate, String? toDate, String? type}) async {
    _isLoadingCommissionReport = true;
    notifyListeners();

    try {
      final result = await _apiService.getCommissionReport(fromDate: fromDate, toDate: toDate, type: type);
      _commissionReport = result.items;
      final summaryJson = result.meta.summary;
      _commissionReportSummary = summaryJson != null ? CommissionReportSummary.fromJson(summaryJson) : null;
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Could not load commission report: $e';
    }

    _isLoadingCommissionReport = false;
    notifyListeners();
  }

  Future<void> refresh() => load();
}
