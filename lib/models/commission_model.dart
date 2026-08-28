import '../utils/parsing.dart';

class Commission {
  final int id;
  final int? saleId;
  final String? saleInvoiceNo;
  final String referenceType;
  final double amount;
  final double paidAmount;
  final double dueAmount;
  final double commissionRate;
  final String commissionType;
  final String? description;
  final bool isPaid;
  final String? paidDate;
  final String? createdAt;

  Commission({
    required this.id,
    this.saleId,
    this.saleInvoiceNo,
    this.referenceType = 'sale',
    this.amount = 0,
    this.paidAmount = 0,
    this.dueAmount = 0,
    this.commissionRate = 0,
    this.commissionType = 'cash',
    this.description,
    this.isPaid = false,
    this.paidDate,
    this.createdAt,
  });

  factory Commission.fromJson(Map<String, dynamic> json) {
    return Commission(
      id: asInt(json['id']),
      saleId: json['sale_id'] != null ? asInt(json['sale_id']) : null,
      saleInvoiceNo: json['sale_invoice_no']?.toString(),
      referenceType: asString(json['reference_type'], 'sale'),
      amount: asDouble(json['amount']),
      paidAmount: asDouble(json['paid_amount']),
      dueAmount: asDouble(json['due_amount']),
      commissionRate: asDouble(json['commission_rate']),
      commissionType: asString(json['commission_type'], 'cash'),
      description: json['description']?.toString(),
      isPaid: asBool(json['is_paid']),
      paidDate: json['paid_date']?.toString(),
      createdAt: json['created_at']?.toString(),
    );
  }
}

class CommissionBreakdownByType {
  final double sale;
  final double newCustomerBonus;
  final double recoveryBonus;
  final double targetBonus;

  CommissionBreakdownByType({
    this.sale = 0,
    this.newCustomerBonus = 0,
    this.recoveryBonus = 0,
    this.targetBonus = 0,
  });

  factory CommissionBreakdownByType.fromJson(Map<String, dynamic> json) {
    return CommissionBreakdownByType(
      sale: asDouble(json['sale']),
      newCustomerBonus: asDouble(json['new_customer_bonus']),
      recoveryBonus: asDouble(json['recovery_bonus']),
      targetBonus: asDouble(json['target_bonus']),
    );
  }
}

class CommissionSummary {
  final double totalEarned;
  final double totalPaid;
  final double totalDue;
  final double monthEarned;
  final CommissionBreakdownByType breakdown;

  CommissionSummary({
    this.totalEarned = 0,
    this.totalPaid = 0,
    this.totalDue = 0,
    this.monthEarned = 0,
    required this.breakdown,
  });

  factory CommissionSummary.fromJson(Map<String, dynamic> json) {
    return CommissionSummary(
      totalEarned: asDouble(json['total_earned']),
      totalPaid: asDouble(json['total_paid']),
      totalDue: asDouble(json['total_due']),
      monthEarned: asDouble(json['month_earned']),
      breakdown: CommissionBreakdownByType.fromJson(
        json['breakdown'] as Map<String, dynamic>? ?? const {},
      ),
    );
  }
}
