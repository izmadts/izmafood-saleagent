import '../utils/parsing.dart';

class SaleCustomerRef {
  final int id;
  final String name;
  final String? code;
  final String? phone;

  SaleCustomerRef({required this.id, required this.name, this.code, this.phone});

  factory SaleCustomerRef.fromJson(Map<String, dynamic> json) {
    return SaleCustomerRef(
      id: asInt(json['id']),
      name: asString(json['name']),
      code: json['code']?.toString(),
      phone: json['phone']?.toString(),
    );
  }
}

class SaleItem {
  final int id;
  final int productId;
  final String productName;
  final double quantity;
  final double unitPrice;
  final double discount;
  final double tax;
  final double totalPrice;

  SaleItem({
    this.id = 0,
    required this.productId,
    this.productName = '',
    required this.quantity,
    required this.unitPrice,
    this.discount = 0,
    this.tax = 0,
    this.totalPrice = 0,
  });

  factory SaleItem.fromJson(Map<String, dynamic> json) {
    return SaleItem(
      id: asInt(json['id']),
      productId: asInt(json['product_id']),
      productName: asString(json['product_name']),
      quantity: asDouble(json['quantity']),
      unitPrice: asDouble(json['unit_price']),
      discount: asDouble(json['discount']),
      tax: asDouble(json['tax']),
      totalPrice: asDouble(json['total_price']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'product_id': productId,
      'quantity': quantity,
      'unit_price': unitPrice,
      if (discount != 0) 'discount': discount,
      if (tax != 0) 'tax': tax,
    };
  }

  /// Client-side estimate (server recomputes the authoritative total).
  double get computedTotal => (quantity * unitPrice) - discount + tax;
}

class Payment {
  final int id;
  final double amount;
  final String paymentDate;
  final String paymentMethod;
  final String? referenceNo;
  final String? notes;
  final String? createdAt;
  // 'pending' (awaiting admin review, no ledger effect yet), 'approved', or
  // 'rejected'. Defaults to 'approved' for safety if an older cached
  // response ever lacks the field.
  final String status;

  Payment({
    this.id = 0,
    required this.amount,
    required this.paymentDate,
    required this.paymentMethod,
    this.referenceNo,
    this.notes,
    this.createdAt,
    this.status = 'approved',
  });

  factory Payment.fromJson(Map<String, dynamic> json) {
    return Payment(
      id: asInt(json['id']),
      amount: asDouble(json['amount']),
      paymentDate: asString(json['payment_date']),
      paymentMethod: asString(json['payment_method']),
      referenceNo: json['reference_no']?.toString(),
      notes: json['notes']?.toString(),
      createdAt: json['created_at']?.toString(),
      status: asString(json['status'], 'approved'),
    );
  }
}

class Sale {
  final int id;
  final String invoiceNo;
  final SaleCustomerRef? customer;
  final String saleDate;
  final String paymentTerm;
  final String status;
  final String statusLabel;
  final String statusColor;
  final double subTotal;
  final double discount;
  final String discountType;
  final double tax;
  final double shippingCost;
  final double totalAmount;
  final double commissionAmount;
  final double commissionPaidAmount;
  final double commissionDueAmount;
  final double paidAmount;
  final double dueAmount;
  final String? notes;
  final String? createdAt;
  final List<SaleItem> items;
  final List<Payment> payments;

  Sale({
    required this.id,
    required this.invoiceNo,
    this.customer,
    this.saleDate = '',
    this.paymentTerm = 'cash',
    this.status = 'draft',
    this.statusLabel = '',
    this.statusColor = '',
    this.subTotal = 0,
    this.discount = 0,
    this.discountType = 'fixed',
    this.tax = 0,
    this.shippingCost = 0,
    this.totalAmount = 0,
    this.commissionAmount = 0,
    this.commissionPaidAmount = 0,
    this.commissionDueAmount = 0,
    this.paidAmount = 0,
    this.dueAmount = 0,
    this.notes,
    this.createdAt,
    this.items = const [],
    this.payments = const [],
  });

  factory Sale.fromJson(Map<String, dynamic> json) {
    final customerJson = json['customer'];
    return Sale(
      id: asInt(json['id']),
      invoiceNo: asString(json['invoice_no']),
      customer: customerJson is Map<String, dynamic> ? SaleCustomerRef.fromJson(customerJson) : null,
      saleDate: asString(json['sale_date']),
      paymentTerm: asString(json['payment_term'], 'cash'),
      status: asString(json['status'], 'draft'),
      statusLabel: asString(json['status_label']),
      statusColor: asString(json['status_color']),
      subTotal: asDouble(json['sub_total']),
      discount: asDouble(json['discount']),
      discountType: asString(json['discount_type'], 'fixed'),
      tax: asDouble(json['tax']),
      shippingCost: asDouble(json['shipping_cost']),
      totalAmount: asDouble(json['total_amount']),
      commissionAmount: asDouble(json['commission_amount']),
      commissionPaidAmount: asDouble(json['commission_paid_amount']),
      commissionDueAmount: asDouble(json['commission_due_amount']),
      paidAmount: asDouble(json['paid_amount']),
      dueAmount: asDouble(json['due_amount']),
      notes: json['notes']?.toString(),
      createdAt: json['created_at']?.toString(),
      items: (json['items'] as List? ?? const [])
          .map((e) => SaleItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      payments: (json['payments'] as List? ?? const [])
          .map((e) => Payment.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  // Only a still-pending draft can be edited/deleted by the agent - once
  // admin confirms (status moves to confirmed/partial/paid) or rejects
  // (cancelled) it, the server locks it (Api\Agent\SaleController::update/
  // destroy) regardless of what this returns. Kept in sync so the edit/
  // delete icons don't show up for a sale that would just be rejected by
  // the server anyway.
  bool get isEditable => status == 'draft';

  /// Body for POST/PUT /sales - sub_total/total_amount/due_amount are
  /// server-computed and must NOT be sent.
  Map<String, dynamic> toRequestJson({
    required int customerId,
    double amountReceived = 0,
  }) {
    return {
      'customer_id': customerId,
      'sale_date': saleDate,
      'payment_term': paymentTerm,
      'status': status,
      if (discount != 0) 'discount': discount,
      if (discount != 0) 'discount_type': discountType,
      if (tax != 0) 'tax': tax,
      if (shippingCost != 0) 'shipping_cost': shippingCost,
      if (notes != null && notes!.isNotEmpty) 'notes': notes,
      if (amountReceived > 0) 'amount_received': amountReceived,
      'items': items.map((i) => i.toJson()).toList(),
    };
  }
}
