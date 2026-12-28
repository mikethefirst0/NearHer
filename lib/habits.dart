import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'cycle.dart';
import 'journal.dart';
import 'style.dart';
import 'handbook.dart';

class Habits extends StatelessWidget {
  const Habits(this.j, this.today, this.change, {super.key});
  final Journal j;
  final DateTime today;
  final ValueChanged<VoidCallback> change;
  Future<void> edit(BuildContext context, [String? id]) async {
    String text = j.routines[id] ?? '';
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (_, update) => AlertDialog(
          title: Text(id == null ? 'Новая привычка' : 'Изменить привычку'),
          content: TextFormField(
            initialValue: text,
            autofocus: true,
            maxLength: 48,
            onChanged: (v) => text = v,
            decoration: InputDecoration(
              hintText: tr('Например, прогулка'),
              errorText: trn(error),
            ),
          ),
          actions: [
            if (id != null)
              TextButton(
                onPressed: () {
                  change(() => j.routines.remove(id));
                  Navigator.pop(ctx);
                },
                child: const Text('В архив'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Отмена'),
            ),
            FilledButton(
              onPressed: () {
                bool ok = false;
                change(() => ok = j.saveRoutine(text, id: id));
                if (ok) {
                  Navigator.pop(ctx);
                } else {
                  update(() => error = 'Укажите новое уникальное название');
                }
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final k = iso(today);
    final done = j.routines.keys
        .where((id) => j.habits.contains('$k:$id'))
        .length;
    return Panel([
      Row(
        children: [
          Expanded(child: title('Забота о себе')),
          const HelpLink(HelpSection.home, 'Привычки'),
          if (j.routines.isNotEmpty)
            Text(
              '$done из ${j.routines.length}',
              style: TextStyle(color: c.primary, fontWeight: FontWeight.w700),
            ),
        ],
      ),
      if (j.routines.isNotEmpty)
        TweenAnimationBuilder<double>(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 280),
          tween: Tween(end: done / j.routines.length),
          builder: (_, v, _) => LinearProgressIndicator(
            value: v,
            borderRadius: BorderRadius.circular(8),
            minHeight: 6,
          ),
        ),
      gap,
      for (final e in j.routines.entries)
        Row(
          children: [
            Expanded(
              child: CheckboxListTile(
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                title: Plain(own(e.value, Journal.defaultRoutines)),
                value: j.habits.contains('$k:${e.key}'),
                onChanged: (v) => change(() {
                  final id = '$k:${e.key}';
                  if (v == true) {
                    j.habits.add(id);
                  } else {
                    j.habits.remove(id);
                  }
                }),
              ),
            ),
            IconButton(
              tooltip: tr('Изменить: ${e.value}'),
              onPressed: () => edit(context, e.key),
              icon: const Icon(Icons.more_horiz),
            ),
          ],
        ),
      if (j.routines.length < 5)
        TextButton.icon(
          onPressed: () => edit(context),
          icon: const Icon(Icons.add),
          label: const Text('Добавить привычку'),
        ),
      if (j.routines.isNotEmpty)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Последние 7 дней'),
          children: [
            for (int i = 0; i < 7; i++)
              Builder(
                builder: (_) {
                  final d = today.subtract(Duration(days: i));
                  final n = j.habits
                      .where((v) => v.startsWith('${iso(d)}:'))
                      .length;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(pretty(d)),
                    trailing: Text(n == 0 ? 'Нет отметок' : 'Отметок: $n'),
                  );
                },
              ),
          ],
        ),
    ]);
  }
}
