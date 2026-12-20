import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/sale_model.dart';
import '../models/task_model.dart';
import '../providers/locale_provider.dart';
import '../providers/sale_provider.dart';
import '../providers/task_provider.dart';
import '../services/api_client.dart';
import '../services/api_service.dart';
import '../utils/formatters.dart';
import '../widgets/add_payment_sheet.dart';
import '../widgets/app_drawer.dart';
import '../widgets/state_views.dart';

/// "Aaj ka Kaam": the agent's daily recovery / order follow-up / promise
/// list (worked out by the server). Every customer stays on it until the
/// agent collects / takes an order, or answers why not (later / promise with
/// date+time, shop closed, refused...).
class TasksScreen extends StatefulWidget {
  /// 0 recovery, 1 orders, 2 promises.
  final int initialTab;
  const TasksScreen({super.key, this.initialTab = 0});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<TaskProvider>().load());
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TaskProvider>();
    final loc = context.watch<LocaleProvider>();
    final tasks = provider.tasks;
    final s = provider.summary;

    // Open on the promises tab when something is broken and nothing else was asked for.
    final initial = widget.initialTab != 0 ? widget.initialTab : (s.broken > 0 ? 2 : 0);

    return DefaultTabController(
      length: 3,
      initialIndex: initial,
      child: Scaffold(
        appBar: AppBar(
          title: Text(loc.t('tasks_title')),
          actions: [
            IconButton(icon: const Icon(Icons.refresh), onPressed: () => provider.load()),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: '${loc.t('tasks_tab_recovery')} (${s.recovery})'),
              Tab(text: '${loc.t('tasks_tab_order')} (${s.order})'),
              Tab(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(child: Text('${loc.t('tasks_tab_promises')} (${s.promises})', overflow: TextOverflow.ellipsis)),
                    if (s.broken > 0) ...[
                      const SizedBox(width: 4),
                      const Icon(Icons.error, size: 16, color: Colors.orangeAccent),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        drawer: const AppDrawer(currentRoute: '/tasks'),
        body: provider.isLoading && tasks == null
            ? const Center(child: CircularProgressIndicator())
            : provider.error != null && tasks == null
                ? ErrorStateView(message: provider.error!, onRetry: () => provider.load())
                : Column(
                    children: [
                      if (s.doneToday > 0 || s.answeredToday > 0)
                        Container(
                          width: double.infinity,
                          color: Colors.green.shade50,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: Text(
                            loc.t('tasks_done_today').replaceAll('{n}', '${s.doneToday + s.answeredToday}'),
                            style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.w600),
                          ),
                        ),
                      if ((tasks?.stopRequests ?? const []).isNotEmpty) _StopRequestsStrip(requests: tasks!.stopRequests),
                      Expanded(
                        child: TabBarView(
                          children: [
                            _TaskList(items: tasks?.recovery ?? const [], emptyKey: 'tasks_empty_recovery'),
                            _TaskList(items: tasks?.order ?? const [], emptyKey: 'tasks_empty_order'),
                            _TaskList(items: tasks?.promises ?? const [], emptyKey: 'tasks_empty_promises'),
                          ],
                        ),
                      ),
                    ],
                  ),
      ),
    );
  }
}

/// One line with the agent's stop requests (pending + decided in the last 14
/// days); tap for the list with admin's notes.
class _StopRequestsStrip extends StatelessWidget {
  final List<StopRequest> requests;
  const _StopRequestsStrip({required this.requests});

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    int count(String s) => requests.where((r) => r.status == s).length;
    return Material(
      color: Colors.orange.shade50,
      child: InkWell(
        onTap: () => _showList(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Icon(Icons.person_off, size: 18, color: Colors.orange.shade800),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  loc
                      .t('stop_requests_strip')
                      .replaceAll('{p}', '${count('pending')}')
                      .replaceAll('{a}', '${count('approved')}')
                      .replaceAll('{r}', '${count('rejected')}'),
                  style: TextStyle(color: Colors.orange.shade900, fontWeight: FontWeight.w600),
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.orange.shade800),
            ],
          ),
        ),
      ),
    );
  }

  void _showList(BuildContext context) {
    final loc = context.read<LocaleProvider>();
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(loc.t('stop_requests_title'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            for (final r in requests)
              ListTile(
                title: Text(r.customerName),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${loc.t('stop_reason_${r.reason}')} - ${r.note}'),
                    if (r.reviewNote != null)
                      Text('${loc.t('stop_admin_note')}: ${r.reviewNote}', style: TextStyle(color: Colors.blue.shade800)),
                    Text(formatDate(r.createdAt?.toIso8601String()), style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  ],
                ),
                isThreeLine: true,
                trailing: _statusChip(loc, r.status),
              ),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(LocaleProvider loc, String status) {
    final color = switch (status) {
      'approved' => Colors.green,
      'rejected' => Colors.red,
      _ => Colors.orange,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.shade50, borderRadius: BorderRadius.circular(12)),
      child: Text(loc.t('stop_status_$status'), style: TextStyle(color: color.shade800, fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }
}

class _TaskList extends StatelessWidget {
  final List<TaskItem> items;
  final String emptyKey;
  const _TaskList({required this.items, required this.emptyKey});

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    final provider = context.read<TaskProvider>();
    return RefreshIndicator(
      onRefresh: () => provider.load(),
      child: items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 80),
                EmptyStateView(icon: Icons.check_circle_outline, message: loc.t(emptyKey)),
              ],
            )
          : ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              itemCount: items.length,
              itemBuilder: (_, i) => _TaskCard(item: items[i]),
            ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  final TaskItem item;
  const _TaskCard({required this.item});

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    final c = item.customer;
    final promise = item.promise;
    final broken = promise?.isBroken ?? false;
    final accent = broken ? Colors.red : (promise != null ? Colors.blue : (item.isRecovery ? Colors.red : Colors.orange));

    final lines = <Widget>[];
    if (promise != null) {
      final when = promise.followUpAt == null
          ? ''
          : promise.hasTime
              ? formatDateTime(promise.followUpAt!.toIso8601String())
              : formatDate(promise.followUpAt!.toIso8601String());
      lines.add(_line(Icons.event, '${loc.t('tasks_promise_label')} (${loc.t(item.isRecovery ? 'tasks_tab_recovery' : 'tasks_tab_order')}): $when', accent, bold: true));
      if (promise.amount != null && promise.amount! > 0) {
        lines.add(_line(Icons.payments, formatMoney(promise.amount!), Colors.black87));
      }
      if ((promise.note ?? '').isNotEmpty) lines.add(_line(Icons.notes, promise.note!, Colors.grey.shade700));
    }
    if (item.isRecovery) {
      lines.add(_line(Icons.account_balance_wallet, '${loc.t('tasks_outstanding')}: ${formatMoney(item.outstanding)}', Colors.red.shade700, bold: true));
      if (item.oldestDueDays != null) {
        lines.add(_line(Icons.schedule, loc.t('tasks_due_days').replaceAll('{n}', '${item.oldestDueDays}'), Colors.grey.shade700));
      }
      if (item.pendingPayments > 0) {
        lines.add(_line(Icons.hourglass_bottom, loc.t('tasks_pending_note').replaceAll('{amount}', formatMoney(item.pendingPayments)), Colors.orange.shade800));
      }
    } else {
      lines.add(_line(Icons.shopping_bag, loc.t('tasks_no_order_days').replaceAll('{n}', '${item.daysSinceOrder}'), Colors.orange.shade800, bold: true));
      lines.add(_line(Icons.repeat, loc.t('tasks_usual_gap').replaceAll('{n}', '${item.expectedGap}'), Colors.grey.shade700));
    }
    if (c.stopPending) {
      lines.add(_line(Icons.person_off, loc.t('stop_pending_line'), Colors.orange.shade800, bold: true));
    }
    if (item.putOffCount >= 2) {
      lines.add(_line(Icons.warning_amber, loc.t('tasks_put_off').replaceAll('{n}', '${item.putOffCount}'), Colors.deepOrange));
    }
    final last = item.lastAnswer;
    if (promise == null && last != null) {
      final reason = (last.reason ?? '').isNotEmpty ? ' - ${loc.t('reason_${last.reason}')}' : '';
      lines.add(_line(Icons.history, '${loc.t('tasks_last_answer')}: ${loc.t('outcome_${last.outcome}')}$reason (${formatDate(last.at?.toIso8601String())})', Colors.grey.shade600));
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: accent.withValues(alpha: broken ? 0.8 : 0.25), width: broken ? 1.5 : 1),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      if (c.place.isNotEmpty)
                        Text(c.place, style: TextStyle(color: Colors.grey.shade600, fontSize: 12), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                if (broken)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(12)),
                    child: Text(loc.t('tasks_promise_broken'), style: TextStyle(color: Colors.red.shade700, fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                if (c.phone != null)
                  IconButton(
                    tooltip: loc.t('tasks_btn_call'),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.call, color: Colors.green.shade700),
                    onPressed: () => launchUrl(Uri(scheme: 'tel', path: c.phone)),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            ...lines,
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: item.isRecovery ? Colors.green.shade700 : Colors.blue.shade700,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    icon: Icon(item.isRecovery ? Icons.payments : Icons.add_shopping_cart, size: 18),
                    label: Text(loc.t(item.isRecovery ? 'tasks_btn_collect' : 'tasks_btn_order'), overflow: TextOverflow.ellipsis),
                    onPressed: () => item.isRecovery ? _collect(context) : _takeOrder(context),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                    onPressed: () => showLaterSheet(context, item),
                    child: Text(loc.t('tasks_btn_later'), overflow: TextOverflow.ellipsis),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.red.shade700, padding: const EdgeInsets.symmetric(horizontal: 6)),
                    onPressed: () => showNotDoneSheet(context, item),
                    child: Text(loc.t('tasks_btn_no'), overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(IconData icon, String text, Color color, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Expanded(child: Text(text, style: TextStyle(color: color, fontWeight: bold ? FontWeight.w600 : FontWeight.normal))),
          ],
        ),
      );

  Future<void> _takeOrder(BuildContext context) async {
    final tasks = context.read<TaskProvider>();
    final sale = context.read<SaleProvider>();
    sale.startNewSale();
    sale.setCustomer(item.customer.id, customerName: item.customer.name);
    await Navigator.pushNamed(context, '/create-sale');
    tasks.load();
  }

  /// Recovery goes against one of the customer's open invoices (payments are
  /// per invoice): straight to the payment sheet when there is one, a picker
  /// when there are several.
  Future<void> _collect(BuildContext context) async {
    final loc = context.read<LocaleProvider>();
    final tasks = context.read<TaskProvider>();
    final messenger = ScaffoldMessenger.of(context);
    List<Sale> open;
    try {
      open = (await ApiService().getSales(customerId: item.customer.id, hasDueOnly: true)).items
          .where((s) => s.customer?.id == item.customer.id && s.collectableAmount > 0.004)
          .toList();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
      return;
    }
    if (!context.mounted) return;
    if (open.isEmpty) {
      messenger.showSnackBar(SnackBar(content: Text(loc.t('collect_no_invoice'))));
      return;
    }
    Sale? chosen = open.length == 1 ? open.first : null;
    chosen ??= await showModalBottomSheet<Sale>(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(loc.t('collect_choose_invoice'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
            for (final s in open)
              ListTile(
                title: Text(s.invoiceNo),
                subtitle: Text(formatDate(s.saleDate)),
                trailing: Text(formatMoney(s.collectableAmount), style: TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.bold)),
                onTap: () => Navigator.pop(ctx, s),
              ),
          ],
        ),
      ),
    );
    if (chosen == null || !context.mounted) return;
    if (await showAddPaymentSheet(context, sale: chosen)) tasks.load();
  }
}

// ======================================================================
// "Later / Promise" sheet
// ======================================================================

Future<void> showLaterSheet(BuildContext context, TaskItem item) async {
  final loc = context.read<LocaleProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _LaterSheet(item: item),
  );
  if (saved == true) {
    messenger.showSnackBar(SnackBar(backgroundColor: Colors.green.shade700, content: Text(loc.t('customers_saved'))));
  }
}

class _LaterSheet extends StatefulWidget {
  final TaskItem item;
  const _LaterSheet({required this.item});

  @override
  State<_LaterSheet> createState() => _LaterSheetState();
}

class _LaterSheetState extends State<_LaterSheet> {
  late DateTime _date;
  TimeOfDay? _time;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  bool _saving = false;
  String? _error;

  DateTime get _today => DateUtils.dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    _date = _today.add(const Duration(days: 1));
    final p = widget.item.promise;
    if (widget.item.isRecovery) {
      final amt = p?.amount ?? 0;
      if (amt > 0) _amount.text = plainAmount(amt);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  int get _maxDays => context.read<TaskProvider>().tasks?.maxPostponeDays ?? 7;

  Future<void> _save() async {
    final loc = context.read<LocaleProvider>();
    if (_time != null && DateUtils.isSameDay(_date, DateTime.now())) {
      final now = TimeOfDay.now();
      if (_time!.hour * 60 + _time!.minute <= now.hour * 60 + now.minute) {
        setState(() => _error = loc.t('later_time_passed'));
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<TaskProvider>().respond(
            widget.item.customer.id,
            kind: widget.item.kind,
            outcome: 'promised',
            followUpDate: apiDate(_date),
            followUpTime: _time == null ? null : '${_time!.hour.toString().padLeft(2, '0')}:${_time!.minute.toString().padLeft(2, '0')}',
            promisedAmount: widget.item.isRecovery ? double.tryParse(_amount.text.trim()) : null,
            note: _note.text.trim(),
          );
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() => _error = e.errors?.values.expand((v) => v).join('\n') ?? e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    Widget chip(String label, DateTime d) => ChoiceChip(
          label: Text(label),
          selected: DateUtils.isSameDay(_date, d),
          onSelected: (_) => setState(() { _date = d; _error = null; }),
        );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(loc.t('later_title'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(widget.item.customer.name, style: TextStyle(color: Colors.grey.shade700)),
            if (widget.item.putOffCount >= 2) ...[
              const SizedBox(height: 8),
              Text(loc.t('later_put_off_warning').replaceAll('{n}', '${widget.item.putOffCount}'),
                  style: const TextStyle(color: Colors.deepOrange, fontWeight: FontWeight.w600)),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                chip(loc.t('later_today'), _today),
                chip(loc.t('later_tomorrow'), _today.add(const Duration(days: 1))),
                chip(loc.t('later_day_after'), _today.add(const Duration(days: 2))),
                ActionChip(
                  avatar: const Icon(Icons.calendar_month, size: 18),
                  label: Text(_date.difference(_today).inDays > 2 ? formatDate(_date.toIso8601String()) : loc.t('later_pick_date')),
                  onPressed: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: _today,
                      lastDate: _today.add(Duration(days: _maxDays)),
                    );
                    if (d != null) setState(() { _date = d; _error = null; });
                  },
                ),
              ],
            ),
            Text(loc.t('later_max_days').replaceAll('{n}', '$_maxDays'), style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.access_time),
              label: Text(_time == null ? loc.t('later_time') : _time!.format(context)),
              onPressed: () async {
                final t = await showTimePicker(context: context, initialTime: _time ?? const TimeOfDay(hour: 17, minute: 0));
                if (t != null) setState(() { _time = t; _error = null; });
              },
            ),
            if (_time != null)
              TextButton(onPressed: () => setState(() { _time = null; _error = null; }), child: Text(loc.t('later_no_time'))),
            if (widget.item.isRecovery) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: loc.t('later_amount'), border: const OutlineInputBorder(), prefixText: 'Rs. '),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: InputDecoration(labelText: loc.t('later_note'), border: const OutlineInputBorder()),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(loc.t('common_save')),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================================================================
// "Not done" sheet - shop closed / refused (with reason) / other (note)
// ======================================================================

const _reasons = ['has_stock', 'competitor', 'rates', 'quality', 'no_money', 'owner_away', 'other'];

/// Reasons for asking admin to stop a customer (server: CustomerStopRequest::REASONS).
const _stopReasons = ['closed_permanently', 'moved', 'competitor', 'bad_payer', 'not_interested', 'other'];

Future<void> showNotDoneSheet(BuildContext context, TaskItem item) async {
  final loc = context.read<LocaleProvider>();
  final messenger = ScaffoldMessenger.of(context);
  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => _NotDoneSheet(item: item),
  );
  if (result != null) {
    messenger.showSnackBar(SnackBar(
      backgroundColor: Colors.green.shade700,
      content: Text(loc.t(result == 'stop' ? 'stop_sent' : 'customers_saved')),
    ));
  }
}

class _NotDoneSheet extends StatefulWidget {
  final TaskItem item;
  const _NotDoneSheet({required this.item});

  @override
  State<_NotDoneSheet> createState() => _NotDoneSheetState();
}

class _NotDoneSheetState extends State<_NotDoneSheet> {
  String _outcome = 'shop_closed';
  String? _reason;
  final _note = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// "Stop this customer" is offered only while it is active and has no
  /// request already waiting.
  bool get _canStop => widget.item.customer.isActive && !widget.item.customer.stopPending;

  Future<void> _save() async {
    final loc = context.read<LocaleProvider>();
    final stop = _outcome == 'stop';
    if ((_outcome == 'refused' || stop) && _reason == null) {
      setState(() => _error = loc.t('reason_required'));
      return;
    }
    if ((_outcome == 'other' || stop) && _note.text.trim().length < 3) {
      setState(() => _error = loc.t('note_required'));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final tasks = context.read<TaskProvider>();
      if (stop) {
        await tasks.requestStop(widget.item.customer.id, reason: _reason!, note: _note.text.trim());
      } else {
        await tasks.respond(
          widget.item.customer.id,
          kind: widget.item.kind,
          outcome: _outcome,
          reason: _outcome == 'refused' ? _reason : null,
          note: _note.text.trim(),
        );
      }
      if (mounted) Navigator.pop(context, stop ? 'stop' : 'saved');
    } on ApiException catch (e) {
      setState(() => _error = e.errors?.values.expand((v) => v).join('\n') ?? e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(loc.t('no_title'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(widget.item.customer.name, style: TextStyle(color: Colors.grey.shade700)),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _outcome,
              // The two reason lists differ, so a reason picked for one does not carry over.
              onChanged: (v) => setState(() {
                if ((v == 'stop') != (_outcome == 'stop')) _reason = null;
                _outcome = v ?? _outcome;
                _error = null;
              }),
              child: Column(
                children: [
                  for (final o in ['shop_closed', 'refused', 'other', if (_canStop) 'stop'])
                    RadioListTile<String>(
                      contentPadding: EdgeInsets.zero,
                      value: o,
                      title: Text(loc.t('outcome_$o'), style: o == 'stop' ? TextStyle(color: Colors.red.shade700, fontWeight: FontWeight.w600) : null),
                    ),
                ],
              ),
            ),
            if (_outcome == 'stop') ...[
              Container(
                padding: const EdgeInsets.all(10),
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(color: Colors.orange.shade50, borderRadius: BorderRadius.circular(8)),
                child: Text(loc.t('stop_info'), style: TextStyle(color: Colors.orange.shade900, fontSize: 13)),
              ),
              Text(loc.t('stop_reason_title'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final r in _stopReasons)
                    ChoiceChip(
                      label: Text(loc.t('stop_reason_$r')),
                      selected: _reason == r,
                      onSelected: (_) => setState(() { _reason = r; _error = null; }),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            if (_outcome == 'refused') ...[
              Text(loc.t('reason_title'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final r in _reasons)
                    ChoiceChip(
                      label: Text(loc.t('reason_$r')),
                      selected: _reason == r,
                      onSelected: (_) => setState(() { _reason = r; _error = null; }),
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: _note,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: _outcome == 'stop'
                    ? loc.t('stop_note_label')
                    : _outcome == 'other'
                        ? loc.t('later_note').replaceAll(RegExp(r'\s*\(.*\)'), '')
                        : loc.t('later_note'),
                border: const OutlineInputBorder(),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(loc.t('common_save')),
            ),
          ],
        ),
      ),
    );
  }
}
