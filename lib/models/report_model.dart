import '../utils/parsing.dart';

class ReportOverview {
  final int totalCustomers;
  final int activeCustomers;
  final double totalSales;
  final double totalCommission;
  final double monthlySales;
  final double monthlyCommission;

  ReportOverview({
    this.totalCustomers = 0,
    this.activeCustomers = 0,
    this.totalSales = 0,
    this.totalCommission = 0,
    this.monthlySales = 0,
    this.monthlyCommission = 0,
  });

  factory ReportOverview.fromJson(Map<String, dynamic> json) {
    return ReportOverview(
      totalCustomers: asInt(json['total_customers']),
      activeCustomers: asInt(json['active_customers']),
      totalSales: asDouble(json['total_sales']),
      totalCommission: asDouble(json['total_commission']),
      monthlySales: asDouble(json['monthly_sales']),
      monthlyCommission: asDouble(json['monthly_commission']),
    );
  }
}

class SalesReportSummary {
  final double totalAmount;
  final double totalPaid;
  final double totalDue;
  final int count;

  SalesReportSummary({this.totalAmount = 0, this.totalPaid = 0, this.totalDue = 0, this.count = 0});

  factory SalesReportSummary.fromJson(Map<String, dynamic> json) {
    return SalesReportSummary(
      totalAmount: asDouble(json['total_amount']),
      totalPaid: asDouble(json['total_paid']),
      totalDue: asDouble(json['total_due']),
      count: asInt(json['count']),
    );
  }
}

class CommissionReportSummary {
  final double totalEarned;
  final double totalPaid;
  final double totalDue;
  final int count;

  CommissionReportSummary({
    this.totalEarned = 0,
    this.totalPaid = 0,
    this.totalDue = 0,
    this.count = 0,
  });

  factory CommissionReportSummary.fromJson(Map<String, dynamic> json) {
    return CommissionReportSummary(
      totalEarned: asDouble(json['total_earned']),
      totalPaid: asDouble(json['total_paid']),
      totalDue: asDouble(json['total_due']),
      count: asInt(json['count']),
    );
  }
}

class MonthTarget {
  final int month;
  final String monthName;
  final double target;
  final double achieved;
  final double achievementPct;
  final double bonus;

  MonthTarget({
    required this.month,
    required this.monthName,
    this.target = 0,
    this.achieved = 0,
    this.achievementPct = 0,
    this.bonus = 0,
  });

  factory MonthTarget.fromJson(Map<String, dynamic> json) {
    return MonthTarget(
      month: asInt(json['month']),
      monthName: asString(json['month_name']),
      target: asDouble(json['target']),
      achieved: asDouble(json['achieved']),
      achievementPct: asDouble(json['achievement_pct']),
      bonus: asDouble(json['bonus']),
    );
  }
}

class CurrentMonthTarget {
  final double sales;
  final double target;
  final double achievementPct;
  final double bonus;

  CurrentMonthTarget({this.sales = 0, this.target = 0, this.achievementPct = 0, this.bonus = 0});

  factory CurrentMonthTarget.fromJson(Map<String, dynamic> json) {
    return CurrentMonthTarget(
      sales: asDouble(json['sales']),
      target: asDouble(json['target']),
      achievementPct: asDouble(json['achievement_pct']),
      bonus: asDouble(json['bonus']),
    );
  }
}

class TargetReport {
  final CurrentMonthTarget currentMonth;
  final List<MonthTarget> monthlyBreakdown;

  TargetReport({required this.currentMonth, this.monthlyBreakdown = const []});

  factory TargetReport.fromJson(Map<String, dynamic> json) {
    return TargetReport(
      currentMonth: CurrentMonthTarget.fromJson(
        json['current_month'] as Map<String, dynamic>? ?? const {},
      ),
      monthlyBreakdown: (json['monthly_breakdown'] as List? ?? const [])
          .map((e) => MonthTarget.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
