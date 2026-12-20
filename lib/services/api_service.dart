import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/agent_model.dart';
import '../models/app_notification_model.dart';
import '../models/auth_result_model.dart';
import '../models/commission_model.dart';
import '../models/company_model.dart';
import '../models/payment_model.dart';
import '../models/customer_model.dart';
import '../models/dashboard_model.dart';
import '../models/golden_club_model.dart';
import '../models/paginated.dart';
import '../models/product_model.dart';
import '../models/report_model.dart';
import '../models/sale_model.dart';
import '../models/task_model.dart';
import '../utils/parsing.dart';
import 'api_client.dart';

/// An in-memory picked image (from camera or gallery) ready to upload -
/// bytes rather than a `dart:io` File so this also works on web.
class RegisterImage {
  final Uint8List bytes;
  final String filename;

  RegisterImage({required this.bytes, required this.filename});
}

/// Typed wrapper around [ApiClient] - one method per endpoint documented at
/// /admin/system/api/docs (base path /api/v1/agent). Every method either
/// returns a parsed model or throws [ApiException].
class ApiService {
  final ApiClient _client = ApiClient.instance;

  void Function()? get onUnauthorized => _client.onUnauthorized;
  set onUnauthorized(void Function()? cb) => _client.onUnauthorized = cb;

  // ============ AUTH ============

  /// Self-service agent sign-up. Public (no token needed) and returns no
  /// token - the account is created pending admin approval. Returns the
  /// server's confirmation message.
  Future<String> registerAgent({
    required Map<String, String> fields,
    required RegisterImage cnicFrontImage,
    required RegisterImage cnicBackImage,
    required RegisterImage personalPhoto,
  }) async {
    final res = await _client.postMultipart(
      '/register',
      auth: false,
      fields: fields,
      files: [
        http.MultipartFile.fromBytes('cnic_front_image', cnicFrontImage.bytes, filename: cnicFrontImage.filename),
        http.MultipartFile.fromBytes('cnic_back_image', cnicBackImage.bytes, filename: cnicBackImage.filename),
        http.MultipartFile.fromBytes('personal_photo', personalPhoto.bytes, filename: personalPhoto.filename),
      ],
    );
    return res.message;
  }

  Future<AuthResult> login(String email, String password, {String deviceName = 'flutter-app'}) async {
    final res = await _client.post(
      '/login',
      auth: false,
      body: {'email': email, 'password': password, 'device_name': deviceName},
    );
    final result = AuthResult.fromJson(res.mapData);
    await _client.saveToken(result.token);
    return result;
  }

  Future<void> logout() async {
    try {
      await _client.post('/logout');
    } finally {
      await _client.clearToken();
    }
  }

  Future<Agent> getMe() async {
    final res = await _client.get('/me');
    return Agent.fromJson(res.mapData);
  }

  Future<void> updateMe(Map<String, dynamic> fields) async {
    await _client.put('/me', body: fields);
  }

  Future<void> changePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async {
    await _client.put('/me/password', body: {
      'current_password': currentPassword,
      'password': password,
      'password_confirmation': passwordConfirmation,
    });
  }

  Future<bool> isLoggedIn() async {
    final token = await _client.token;
    return token != null && token.isNotEmpty;
  }

  /// Tells the backend where to deliver this agent's push notifications.
  /// Safe to call repeatedly - the backend just overwrites the stored token.
  Future<void> registerDeviceToken(String token, {required String platform}) async {
    await _client.post('/device-token', body: {
      'token': token,
      'platform': platform,
    });
  }

  // ============ NOTIFICATIONS ============

  Future<Paginated<AppNotification>> getNotifications({int page = 1}) async {
    final res = await _client.get('/notifications', query: {'page': page});
    return Paginated(
      items: res.listData.map((e) => AppNotification.fromJson(e as Map<String, dynamic>)).toList(),
      meta: PageMeta.fromJson(res.meta),
    );
  }

  Future<int> getUnreadNotificationCount() async {
    final res = await _client.get('/notifications/unread-count');
    return asInt(res.mapData['unread_count']);
  }

  Future<void> markNotificationRead(int id) async {
    await _client.post('/notifications/$id/read');
  }

  Future<void> markAllNotificationsRead() async {
    await _client.post('/notifications/read-all');
  }

  // ============ DASHBOARD ============

  Future<Dashboard> getDashboard() async {
    final res = await _client.get('/dashboard');
    return Dashboard.fromJson(res.mapData);
  }

  // ============ TASKS ("Aaj ka Kaam") ============

  Future<TaskList> getTasks() async {
    final res = await _client.get('/tasks');
    return TaskList.fromJson(res.mapData);
  }

  /// The agent's answer on one customer: outcome 'promised' (with
  /// [followUpDate] yyyy-mm-dd and optional [followUpTime] HH:mm),
  /// 'shop_closed', 'refused' (needs [reason]) or 'other' (needs [note]).
  Future<TaskSummary> respondTask(
    int customerId, {
    required String kind,
    required String outcome,
    String? followUpDate,
    String? followUpTime,
    double? promisedAmount,
    String? reason,
    String? note,
  }) async {
    final res = await _client.post('/tasks/$customerId/respond', body: {
      'kind': kind,
      'outcome': outcome,
      'follow_up_date': ?followUpDate,
      'follow_up_time': ?followUpTime,
      'promised_amount': ?promisedAmount,
      if (reason != null && reason.isNotEmpty) 'reason': reason,
      if (note != null && note.isNotEmpty) 'note': note,
    });
    return TaskSummary.fromJson(res.mapData['summary'] as Map<String, dynamic>?);
  }

  /// Asks admin to stop (deactivate) a customer. Nothing changes until an
  /// admin approves it in WSERP.
  Future<void> requestCustomerStop(int customerId, {required String reason, required String note}) async {
    await _client.post('/tasks/$customerId/stop-request', body: {'reason': reason, 'note': note});
  }

  // ============ CUSTOMERS ============

  Future<Paginated<Customer>> getCustomers({int page = 1, String search = ''}) async {
    final res = await _client.get('/customers', query: {'page': page, 'search': search});
    return Paginated(
      items: res.listData.map((e) => Customer.fromJson(e as Map<String, dynamic>)).toList(),
      meta: PageMeta.fromJson(res.meta),
    );
  }

  Future<Customer> getCustomer(int id) async {
    final res = await _client.get('/customers/$id');
    return Customer.fromJson(res.mapData);
  }

  Future<Customer> createCustomer(Customer customer, {int? customerGroupId}) async {
    final res = await _client.post(
      '/customers',
      body: customer.toRequestJson(customerGroupId: customerGroupId),
    );
    return Customer.fromJson(res.mapData);
  }

  Future<Customer> updateCustomer(int id, Customer customer, {int? customerGroupId}) async {
    final res = await _client.put(
      '/customers/$id',
      body: customer.toRequestJson(customerGroupId: customerGroupId),
    );
    return Customer.fromJson(res.mapData);
  }

  Future<void> deleteCustomer(int id) async {
    await _client.delete('/customers/$id');
  }

  Future<List<CustomerGroup>> getCustomerGroups() async {
    final res = await _client.get('/customer-groups');
    return res.listData.map((e) => CustomerGroup.fromJson(e as Map<String, dynamic>)).toList();
  }

  // ============ PRODUCTS ============

  Future<List<Product>> getProducts({String search = '', int? customerId}) async {
    final res = await _client.get('/products', query: {
      'search': search,
      'customer_id': ?customerId,
    });
    return res.listData.map((e) => Product.fromJson(e as Map<String, dynamic>)).toList();
  }

  // ============ SALES ============

  Future<Paginated<Sale>> getSales({
    int page = 1,
    String? status,
    String? fromDate,
    String? toDate,
    String? search,
    bool hasDueOnly = false,
    int? customerId,
  }) async {
    final res = await _client.get('/sales', query: {
      'customer_id': ?customerId,
      'page': page,
      'status': ?status,
      'from_date': ?fromDate,
      'to_date': ?toDate,
      'search': ?search,
      if (hasDueOnly) 'has_due': 1,
    });
    return Paginated(
      items: res.listData.map((e) => Sale.fromJson(e as Map<String, dynamic>)).toList(),
      meta: PageMeta.fromJson(res.meta),
    );
  }

  /// The agent's own payment history (every payment submitted against their
  /// invoices, with pending/approved/rejected state) plus headline totals.
  Future<({Paginated<PaymentRecord> page, PaymentSummary summary})> getPayments({
    int page = 1,
    String? status,
    String? search,
  }) async {
    final res = await _client.get('/payments', query: {
      'page': page,
      'status': ?status,
      'search': ?search,
    });
    final list = Paginated(
      items: res.listData.map((e) => PaymentRecord.fromJson(e as Map<String, dynamic>)).toList(),
      meta: PageMeta.fromJson(res.meta),
    );
    return (page: list, summary: PaymentSummary.fromJson(res.meta?['summary'] as Map<String, dynamic>?));
  }

  /// Business name/phone/address for the invoice letterhead.
  Future<CompanyInfo> getCompany() async {
    final res = await _client.get('/company');
    return CompanyInfo.fromJson(res.mapData);
  }

  Future<Sale> getSaleDetail(int id) async {
    final res = await _client.get('/sales/$id');
    return Sale.fromJson(res.mapData);
  }

  Future<Sale> createSale(Sale sale, {required int customerId, double amountReceived = 0}) async {
    final res = await _client.post(
      '/sales',
      body: sale.toRequestJson(customerId: customerId, amountReceived: amountReceived),
    );
    return Sale.fromJson(res.mapData);
  }

  Future<Sale> updateSale(int id, Sale sale, {required int customerId}) async {
    final res = await _client.put('/sales/$id', body: sale.toRequestJson(customerId: customerId));
    return Sale.fromJson(res.mapData);
  }

  Future<void> deleteSale(int id) async {
    await _client.delete('/sales/$id');
  }

  Future<void> addPayment(
    int saleId, {
    required double amount,
    required String paymentDate,
    required String paymentMethod,
    String? referenceNo,
    String? notes,
  }) async {
    await _client.post('/sales/$saleId/payments', body: {
      'amount': amount,
      'payment_date': paymentDate,
      'payment_method': paymentMethod,
      if (referenceNo != null && referenceNo.isNotEmpty) 'reference_no': referenceNo,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    });
  }

  // ============ COMMISSIONS ============

  Future<Paginated<Commission>> getCommissions({
    int page = 1,
    String? type,
    String? status,
    String? fromDate,
    String? toDate,
  }) async {
    final res = await _client.get('/commissions', query: {
      'page': page,
      'type': ?type,
      'status': ?status,
      'from_date': ?fromDate,
      'to_date': ?toDate,
    });
    return Paginated(
      items: res.listData.map((e) => Commission.fromJson(e as Map<String, dynamic>)).toList(),
      meta: PageMeta.fromJson(res.meta),
    );
  }

  Future<CommissionSummary> getCommissionSummary() async {
    final res = await _client.get('/commissions/summary');
    return CommissionSummary.fromJson(res.mapData);
  }

  // ============ REPORTS ============

  Future<ReportOverview> getReportOverview() async {
    final res = await _client.get('/reports/overview');
    return ReportOverview.fromJson(res.mapData);
  }

  Future<Paginated<Sale>> getSalesReport({String? fromDate, String? toDate, String? status}) async {
    final res = await _client.get('/reports/sales', query: {
      'from_date': ?fromDate,
      'to_date': ?toDate,
      'status': ?status,
    });
    return Paginated(
      items: res.listData.map((e) => Sale.fromJson(e as Map<String, dynamic>)).toList(),
      meta: PageMeta.fromJson(res.meta),
    );
  }

  Future<Paginated<Commission>> getCommissionReport({
    String? fromDate,
    String? toDate,
    String? type,
  }) async {
    final res = await _client.get('/reports/commission', query: {
      'from_date': ?fromDate,
      'to_date': ?toDate,
      'type': ?type,
    });
    return Paginated(
      items: res.listData.map((e) => Commission.fromJson(e as Map<String, dynamic>)).toList(),
      meta: PageMeta.fromJson(res.meta),
    );
  }

  Future<TargetReport> getTargetReport({int? year}) async {
    final res = await _client.get('/reports/target', query: {'year': ?year});
    return TargetReport.fromJson(res.mapData);
  }

  // ============ GOLDEN CLUB ============

  Future<GoldenClubDashboard> getGoldenClubDashboard() async {
    final res = await _client.get('/golden-club/dashboard');
    return GoldenClubDashboard.fromJson(res.mapData);
  }

  Future<Paginated<Customer>> getGoldenClubCustomers({int page = 1, String search = ''}) async {
    final res = await _client.get('/golden-club/customers', query: {
      'page': page,
      if (search.isNotEmpty) 'search': search,
    });
    return Paginated(
      items: res.listData.map((e) => Customer.fromJson(e as Map<String, dynamic>)).toList(),
      meta: PageMeta.fromJson(res.meta),
    );
  }

  Future<List<Reward>> getGoldenClubRewards() async {
    final res = await _client.get('/golden-club/rewards');
    return res.listData.map((e) => Reward.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// The server's message differs by outcome - a lucky-draw-entry reward
  /// delivers immediately, everything else lands pending admin approval -
  /// so the caller needs the actual text, not just a bool.
  Future<String> redeemReward(int rewardId, {required int customerId}) async {
    final res = await _client.post('/golden-club/rewards/$rewardId/redeem', body: {'customer_id': customerId});
    return res.message;
  }
}
