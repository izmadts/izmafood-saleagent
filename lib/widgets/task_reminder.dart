import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:provider/provider.dart';
import '../providers/locale_provider.dart';
import '../providers/task_provider.dart';
import '../utils/formatters.dart';

/// Dashboard card: today's counts, taps through to "Aaj ka Kaam". Hidden
/// when the server doesn't offer /tasks yet (older backend).
class TodayTasksCard extends StatelessWidget {
  const TodayTasksCard({super.key});

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<TaskProvider>();
    final loc = context.watch<LocaleProvider>();
    if (!tasks.available || (tasks.tasks == null && !tasks.isLoading)) return const SizedBox.shrink();

    final s = tasks.summary;
    final allDone = tasks.tasks != null && s.pendingTotal == 0;
    final color = allDone ? Colors.green : (s.broken > 0 ? Colors.red : Colors.blue);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: color.shade700,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => Navigator.pushNamed(context, '/tasks'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(allDone ? Icons.task_alt : Icons.checklist, color: Colors.white, size: 36),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(loc.t('tasks_title'), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      if (tasks.tasks == null)
                        const LinearProgressIndicator(color: Colors.white, backgroundColor: Colors.white24)
                      else if (allDone)
                        Text(loc.t('dash_tasks_all_done'), style: const TextStyle(color: Colors.white))
                      else ...[
                        Text(
                          loc.t('dash_tasks_line')
                              .replaceAll('{r}', '${s.recovery}')
                              .replaceAll('{o}', '${s.order}')
                              .replaceAll('{p}', '${s.promises}'),
                          style: const TextStyle(color: Colors.white),
                        ),
                        if (s.broken > 0)
                          Text(loc.t('popup_broken').replaceAll('{n}', '${s.broken}'),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const _storage = FlutterSecureStorage();
const _popupKey = 'task_popup_shown';

/// Shows "work left over" once a day - and again the same day if more
/// promises have broken since. Never throws: storage trouble just skips it.
Future<void> maybeShowDailyTaskPopup(BuildContext context, TaskProvider tasks) async {
  final s = tasks.summary;
  if (!tasks.available || tasks.tasks == null || (s.broken == 0 && s.pendingTotal == 0)) return;

  final stamp = '${apiDate(DateTime.now())}|${s.broken}';
  try {
    if (await _storage.read(key: _popupKey) == stamp) return;
    await _storage.write(key: _popupKey, value: stamp);
  } catch (_) {
    return;
  }
  if (!context.mounted) return;

  final loc = context.read<LocaleProvider>();
  final open = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      icon: Icon(s.broken > 0 ? Icons.warning_amber_rounded : Icons.checklist, color: s.broken > 0 ? Colors.red : Colors.blue, size: 40),
      title: Text(loc.t('popup_title')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (s.broken > 0)
            Text(loc.t('popup_broken').replaceAll('{n}', '${s.broken}'),
                textAlign: TextAlign.center, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 6),
          Text(loc.t('popup_pending').replaceAll('{n}', '${s.pendingTotal}'), textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(
            loc.t('dash_tasks_line').replaceAll('{r}', '${s.recovery}').replaceAll('{o}', '${s.order}').replaceAll('{p}', '${s.promises}'),
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade700),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(loc.t('popup_later'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(loc.t('popup_open'))),
      ],
    ),
  );
  if (open == true && context.mounted) Navigator.pushNamed(context, '/tasks');
}
