import '../utils/parsing.dart';

/// One payment the agent submitted against one of their invoices, as listed
/// on the Payments screen (GET /payments). Distinct from `Payment` in
/// sale_model.dart, which is a payment nested inside a single sale's detail.
class PaymentRecord {
  final int id;
  final int saleId;
  final String invoiceNo;
  final String customerName;
  final double amount;
  final String paymentDate;
  final String paymentMethod;
  final String? referenceNo;
  final String? notes;

  /// 'pending' (awaiting admin approval, no ledger effect yet), 'approved',
  /// or 'rejected'.
  final String status;
  final String? createdAt;

  PaymentRecord({
    required this.id,
    required this.saleId,
    required this.invoiceNo,
    required this.customerName,
    required this.amount,
    required this.paymentDate,
    required this.paymentMethod,
    this.referenceNo,
    this.notes,
    this.status = 'approved',
    this.createdAt,
  });

  factory PaymentRecord.fromJson(Map<String, dynamic> json) {
    return PaymentRecord(
      id: asInt(json['id']),
      saleId: asInt(json['sale_id']),
      invoiceNo: asString(json['invoice_no']),
      customerName: asString(json['customer_name']),
      amount: asDouble(json['amount']),
      paymentDate: asString(json['payment_date']),
      paymentMethod: asString(json['payment_method']),
      referenceNo: json['reference_no']?.toString(),
      notes: json['notes']?.toString(),
      status: asString(json['status'], 'approved'),
      createdAt: json['created_at']?.toString(),
    );
  }
}

/// Totals shown at the top of the Payments screen (`meta.summary`).
class PaymentSummary {
  final double approvedTotal;
  final double pendingTotal;
  final double rejectedTotal;
  final int pendingCount;
  final double outstandingTotal;

  const PaymentSummary({
    this.approvedTotal = 0,
    this.pendingTotal = 0,
    this.rejectedTotal = 0,
    this.pendingCount = 0,
    this.outstandingTotal = 0,
  });

  factory PaymentSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const PaymentSummary();
    return PaymentSummary(
      approvedTotal: asDouble(json['approved_total']),
      pendingTotal: asDouble(json['pending_total']),
      rejectedTotal: asDouble(json['rejected_total']),
      pendingCount: asInt(json['pending_count']),
      outstandingTotal: asDouble(json['outstanding_total']),
    );
  }
}
