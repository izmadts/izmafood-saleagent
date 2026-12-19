import '../utils/parsing.dart';

/// "Aaj ka Kaam" (GET /tasks) - the agent's daily recovery / order
/// follow-up / promise list, worked out by the server from the ledger.
class TaskSummary {
  final int recovery;
  final int order;
  final int promises;
  final int broken;
  final int answeredToday;
  final int doneToday;
  final int pendingTotal;

  const TaskSummary({
    this.recovery = 0,
    this.order = 0,
    this.promises = 0,
    this.broken = 0,
    this.answeredToday = 0,
    this.doneToday = 0,
    this.pendingTotal = 0,
  });

  factory TaskSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const TaskSummary();
    return TaskSummary(
      recovery: asInt(json['recovery']),
      order: asInt(json['order']),
      promises: asInt(json['promises']),
      broken: asInt(json['broken']),
      answeredToday: asInt(json['answered_today']),
      doneToday: asInt(json['done_today']),
      pendingTotal: asInt(json['pending_total']),
    );
  }
}

class TaskCustomer {
  final int id;
  final String code;
  final String name;
  final String? phone;
  final String? address;
  final String? city;

  TaskCustomer({required this.id, required this.code, required this.name, this.phone, this.address, this.city});

  factory TaskCustomer.fromJson(Map<String, dynamic> json) => TaskCustomer(
        id: asInt(json['id']),
        code: asString(json['code']),
        name: asString(json['name']),
        phone: (json['phone']?.toString().trim().isEmpty ?? true) ? null : json['phone'].toString(),
        address: json['address']?.toString(),
        city: json['city']?.toString(),
      );

  String get place => [
        if ((address ?? '').isNotEmpty) address!,
        if ((city ?? '').isNotEmpty) city!,
      ].join(', ');
}

class TaskPromise {
  final int id;
  final DateTime? followUpAt;
  final bool hasTime;
  final double? amount;
  final String? note;
  final bool isBroken;

  TaskPromise({required this.id, this.followUpAt, this.hasTime = false, this.amount, this.note, this.isBroken = false});

  factory TaskPromise.fromJson(Map<String, dynamic> json) => TaskPromise(
        id: asInt(json['id']),
        followUpAt: json['follow_up_at'] == null ? null : DateTime.tryParse(json['follow_up_at'].toString())?.toLocal(),
        hasTime: asBool(json['has_time']),
        amount: json['amount'] == null ? null : asDouble(json['amount']),
        note: json['note']?.toString(),
        isBroken: asBool(json['is_broken']),
      );
}

class TaskLastAnswer {
  final String outcome;
  final String? reason;
  final String? note;
  final DateTime? at;

  TaskLastAnswer({required this.outcome, this.reason, this.note, this.at});

  factory TaskLastAnswer.fromJson(Map<String, dynamic> json) => TaskLastAnswer(
        outcome: asString(json['outcome']),
        reason: json['reason']?.toString(),
        note: json['note']?.toString(),
        at: json['at'] == null ? null : DateTime.tryParse(json['at'].toString())?.toLocal(),
      );
}

class TaskItem {
  final String kind; // recovery | order
  final TaskCustomer customer;
  final double outstanding;
  final double pendingPayments;
  final int? oldestDueDays;
  final String? lastOrderDate;
  final int daysSinceOrder;
  final int expectedGap;
  final int putOffCount;
  final TaskPromise? promise;
  final TaskLastAnswer? lastAnswer;

  TaskItem({
    required this.kind,
    required this.customer,
    this.outstanding = 0,
    this.pendingPayments = 0,
    this.oldestDueDays,
    this.lastOrderDate,
    this.daysSinceOrder = 0,
    this.expectedGap = 7,
    this.putOffCount = 0,
    this.promise,
    this.lastAnswer,
  });

  bool get isRecovery => kind == 'recovery';

  factory TaskItem.fromJson(Map<String, dynamic> json) => TaskItem(
        kind: asString(json['kind'], 'recovery'),
        customer: TaskCustomer.fromJson(json['customer'] as Map<String, dynamic>),
        outstanding: asDouble(json['outstanding']),
        pendingPayments: asDouble(json['pending_payments']),
        oldestDueDays: json['oldest_due_days'] == null ? null : asInt(json['oldest_due_days']),
        lastOrderDate: json['last_order_date']?.toString(),
        daysSinceOrder: asInt(json['days_since_order']),
        expectedGap: asInt(json['expected_gap'], 7),
        putOffCount: asInt(json['put_off_count']),
        promise: json['promise'] is Map<String, dynamic> ? TaskPromise.fromJson(json['promise']) : null,
        lastAnswer: json['last_answer'] is Map<String, dynamic> ? TaskLastAnswer.fromJson(json['last_answer']) : null,
      );
}

class TaskList {
  final TaskSummary summary;
  final List<TaskItem> recovery;
  final List<TaskItem> order;
  final List<TaskItem> promises;
  final int maxPostponeDays;

  TaskList({
    required this.summary,
    this.recovery = const [],
    this.order = const [],
    this.promises = const [],
    this.maxPostponeDays = 7,
  });

  factory TaskList.fromJson(Map<String, dynamic> json) {
    List<TaskItem> list(String key) =>
        (json[key] as List? ?? const []).map((e) => TaskItem.fromJson(e as Map<String, dynamic>)).toList();
    final settings = json['settings'] as Map<String, dynamic>?;
    return TaskList(
      summary: TaskSummary.fromJson(json['summary'] as Map<String, dynamic>?),
      recovery: list('recovery'),
      order: list('order'),
      promises: list('promises'),
      maxPostponeDays: asInt(settings?['max_postpone_days'], 7),
    );
  }
}
