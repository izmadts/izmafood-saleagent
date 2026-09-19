import 'package:flutter/material.dart';
import '../models/paginated.dart';
import '../models/payment_model.dart';
import '../models/sale_model.dart';
import '../services/api_client.dart';
import '../services/api_service.dart';
import '../utils/formatters.dart';

/// State behind the dedicated Payments screen: the agent's outstanding
/// invoices (Collect tab) and everything they've already submitted, with its
/// approval state (History tab) - plus submitting a new payment.
class PaymentProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService();

  // ---- Outstanding invoices ----
  List<Sale> _outstanding = [];
  PageMeta _outstandingMeta = PageMeta();
  bool _isLoadingOutstanding = false;
  bool _isLoadingMoreOutstanding = false;
  String? _outstandingError;
  String _search = '';

  // ---- History ----
  List<PaymentRecord> _history = [];
  PageMeta _historyMeta = PageMeta();
  PaymentSummary _summary = const PaymentSummary();
  bool _isLoadingHistory = false;
  bool _isLoadingMoreHistory = false;
  String? _historyError;
  String? _statusFilter;

  List<Sale> get outstanding => _outstanding;
  bool get isLoadingOutstanding => _isLoadingOutstanding;
  bool get isLoadingMoreOutstanding => _isLoadingMoreOutstanding;
  bool get hasMoreOutstanding => _outstandingMeta.hasMore;
  String? get outstandingError => _outstandingError;

  List<PaymentRecord> get history => _history;
  PaymentSummary get summary => _summary;
  bool get isLoadingHistory => _isLoadingHistory;
  bool get isLoadingMoreHistory => _isLoadingMoreHistory;
  bool get hasMoreHistory => _historyMeta.hasMore;
  String? get historyError => _historyError;
  String? get statusFilter => _statusFilter;

  // ============ OUTSTANDING ============

  /// The server already filters with has_due=1, but a server that hasn't been
  /// updated yet ignores that and returns every invoice - so paid/cancelled
  /// ones are dropped here too rather than shown as "collectable".
  static bool _isOutstanding(Sale sale) =>
      sale.dueAmount > 0 && sale.status != 'cancelled' && sale.status != 'paid';

  Future<void> loadOutstanding({String? search}) async {
    if (search != null) _search = search.trim();
    _isLoadingOutstanding = true;
    _outstandingError = null;
    notifyListeners();

    try {
      final result = await _apiService.getSales(hasDueOnly: true, search: _search.isEmpty ? null : _search);
      _outstanding = result.items.where(_isOutstanding).toList();
      _outstandingMeta = result.meta;
    } on ApiException catch (e) {
      _outstandingError = e.message;
    } catch (e) {
      _outstandingError = 'Could not load invoices. Please try again.';
    }

    _isLoadingOutstanding = false;
    notifyListeners();
  }

  Future<void> loadMoreOutstanding() async {
    if (!hasMoreOutstanding || _isLoadingMoreOutstanding) return;
    _isLoadingMoreOutstanding = true;
    notifyListeners();

    try {
      final result = await _apiService.getSales(
        page: _outstandingMeta.currentPage + 1,
        hasDueOnly: true,
        search: _search.isEmpty ? null : _search,
      );
      _outstanding = [..._outstanding, ...result.items.where(_isOutstanding)];
      _outstandingMeta = result.meta;
    } catch (_) {
      // Keep what's already shown; pull-to-refresh retries.
    }

    _isLoadingMoreOutstanding = false;
    notifyListeners();
  }

  // ============ HISTORY ============

  Future<void> loadHistory({String? status, bool keepFilter = false}) async {
    if (!keepFilter) _statusFilter = status;
    _isLoadingHistory = true;
    _historyError = null;
    notifyListeners();

    try {
      final result = await _apiService.getPayments(status: _statusFilter);
      _history = result.page.items;
      _historyMeta = result.page.meta;
      _summary = result.summary;
    } on ApiException catch (e) {
      // A server that hasn't been updated yet 404s here - say so plainly
      // instead of showing an empty "nothing recorded" list.
      _historyError = e.statusCode == 404
          ? 'Payment history is not available yet - the server needs to be updated.'
          : e.message;
    } catch (e) {
      _historyError = 'Could not load payments. Please try again.';
    }

    _isLoadingHistory = false;
    notifyListeners();
  }

  Future<void> loadMoreHistory() async {
    if (!hasMoreHistory || _isLoadingMoreHistory) return;
    _isLoadingMoreHistory = true;
    notifyListeners();

    try {
      final result = await _apiService.getPayments(page: _historyMeta.currentPage + 1, status: _statusFilter);
      _history = [..._history, ...result.page.items];
      _historyMeta = result.page.meta;
    } catch (_) {
      // Keep what's already shown.
    }

    _isLoadingMoreHistory = false;
    notifyListeners();
  }

  Future<void> refreshAll() async {
    await Future.wait([
      loadOutstanding(),
      loadHistory(keepFilter: true),
    ]);
  }

  // ============ SUBMIT ============

  /// Submits a payment against [saleId]. Returns null on success, otherwise a
  /// readable error to show the agent (the server re-checks the same cap the
  /// app already enforces, e.g. if another payment was submitted meanwhile).
  Future<String?> submitPayment({
    required int saleId,
    required double amount,
    required DateTime paymentDate,
    required String paymentMethod,
    String? referenceNo,
    String? notes,
  }) async {
    try {
      await _apiService.addPayment(
        saleId,
        amount: amount,
        paymentDate: apiDate(paymentDate),
        paymentMethod: paymentMethod,
        referenceNo: referenceNo,
        notes: notes,
      );
    } on ApiException catch (e) {
      return e.message;
    } catch (e) {
      return 'Could not submit the payment. Please check your connection and try again.';
    }

    // The lists are now stale (balances and the history changed) - reload
    // quietly; the caller has already got its answer.
    refreshAll();
    return null;
  }
}
