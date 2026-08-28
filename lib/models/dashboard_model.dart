import '../utils/parsing.dart';

class CurrentMonthStats {
  final double totalAmount;
  final double commission;
  final double paid;

  CurrentMonthStats({this.totalAmount = 0, this.commission = 0, this.paid = 0});

  factory CurrentMonthStats.fromJson(Map<String, dynamic> json) {
    return CurrentMonthStats(
      totalAmount: asDouble(json['total_amount']),
      commission: asDouble(json['commission']),
      paid: asDouble(json['paid']),
    );
  }
}

class CommissionBreakdown {
  final double saleCommission;
  final double newCustomerBonus;
  final double recoveryBonus;
  final double targetBonus;

  CommissionBreakdown({
    this.saleCommission = 0,
    this.newCustomerBonus = 0,
    this.recoveryBonus = 0,
    this.targetBonus = 0,
  });

  factory CommissionBreakdown.fromJson(Map<String, dynamic> json) {
    return CommissionBreakdown(
      saleCommission: asDouble(json['sale_commission']),
      newCustomerBonus: asDouble(json['new_customer_bonus']),
      recoveryBonus: asDouble(json['recovery_bonus']),
      targetBonus: asDouble(json['target_bonus']),
    );
  }
}

class MonthlySalesChart {
  final List<String> labels;
  final List<double> data;

  MonthlySalesChart({this.labels = const [], this.data = const []});

  factory MonthlySalesChart.fromJson(Map<String, dynamic> json) {
    return MonthlySalesChart(
      labels: (json['labels'] as List? ?? const []).map((e) => e.toString()).toList(),
      data: (json['data'] as List? ?? const []).map((e) => asDouble(e)).toList(),
    );
  }
}

class Dashboard {
  final double totalSales;
  final double totalPaid;
  final double totalDue;
  final int totalTransactions;
  final double recoveryRate;
  final CurrentMonthStats currentMonth;
  final CommissionBreakdown commissionBreakdown;
  final double totalCommission;
  final int totalCustomers;
  final int newCustomersThisMonth;
  final MonthlySalesChart monthlySalesChart;

  Dashboard({
    this.totalSales = 0,
    this.totalPaid = 0,
    this.totalDue = 0,
    this.totalTransactions = 0,
    this.recoveryRate = 0,
    required this.currentMonth,
    required this.commissionBreakdown,
    this.totalCommission = 0,
    this.totalCustomers = 0,
    this.newCustomersThisMonth = 0,
    required this.monthlySalesChart,
  });

  factory Dashboard.fromJson(Map<String, dynamic> json) {
    return Dashboard(
      totalSales: asDouble(json['total_sales']),
      totalPaid: asDouble(json['total_paid']),
      totalDue: asDouble(json['total_due']),
      totalTransactions: asInt(json['total_transactions']),
      recoveryRate: asDouble(json['recovery_rate']),
      currentMonth: CurrentMonthStats.fromJson(
        json['current_month'] as Map<String, dynamic>? ?? const {},
      ),
      commissionBreakdown: CommissionBreakdown.fromJson(
        json['commission_breakdown'] as Map<String, dynamic>? ?? const {},
      ),
      totalCommission: asDouble(json['total_commission']),
      totalCustomers: asInt(json['total_customers']),
      newCustomersThisMonth: asInt(json['new_customers_this_month']),
      monthlySalesChart: MonthlySalesChart.fromJson(
        json['monthly_sales_chart'] as Map<String, dynamic>? ?? const {},
      ),
    );
  }
}
