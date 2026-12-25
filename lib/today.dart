import 'package:material_ui/material_ui.dart';

import 'cycle.dart';
import 'journal.dart';
import 'style.dart';
import 'planning.dart';
import 'diary.dart';
import 'habits.dart';
import 'calendar.dart';

class Today extends StatelessWidget {
  const Today(this.j, this.r, this.mark, this.change, this.open, {super.key});
  final Journal j;
  final Rhythm r;
  final ValueChanged<DateTime> mark;
  final ValueChanged<VoidCallback> change;
  final ValueChanged<int> open;
  @override
  Widget build(BuildContext context) {
    final day = r.today;
    final key = iso(day);
    final status = j.feelings[key];
    final c = Theme.of(context).colorScheme;
    final next = r.next;
    final nearest = upcoming(j.dates, day).firstOrNull;
    final count = j.routines.keys
        .where((id) => j.habits.contains('$key:$id'))
        .length;
    final changed = j.entries.containsKey(key);
    final display = next == null
        ? r.paused
              ? 'Прогноз на паузе'
              : 'Добавьте даты в календаре'
        : next.isBefore(day)
        ? 'Ориентир прошёл · ${pretty(next)}'
        : '${relativeDay(next, day)} · ${pretty(next)}';
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title(
          r.day == null
              ? 'Начните с первой отметки'
              : r.paused && r.phase == 'unknown'
              ? 'Ваш цикл'
              : phases[r.phase]!,
        ),
        if (next != null)
          Text('Начало месячных', style: Theme.of(context).textTheme.bodySmall),
        Text(
          display,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: c.onPrimaryContainer,
          ),
        ),
        if (r.typical != null) ...[
          const SizedBox(height: 6),
          Text(
            'Обычно ${r.typical} дн.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Calendar(day, j, mark),
        Panel([
          LayoutBuilder(
            builder: (ctx, box) {
              final stacked =
                  box.maxWidth < 270 ||
                  MediaQuery.textScalerOf(ctx).scale(16) > 21;
              final ring = SizedBox.square(
                dimension: stacked ? 104 : box.maxWidth * .39,
                child: FittedBox(child: Ring(r)),
              );
              return stacked
                  ? Column(children: [ring, gap, info])
                  : Row(
                      children: [
                        ring,
                        const SizedBox(width: 16),
                        Expanded(child: info),
                      ],
                    );
            },
          ),
          gap,
          FilledButton(
            onPressed: () => mark(day),
            child: Text(
              j.days.contains(key)
                  ? 'Снять отметку за сегодня'
                  : 'Отметить день месячных',
            ),
          ),
        ], tint: true),
        if (nearest != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_available_outlined),
            title: Text(nearest.key),
            subtitle: Text(
              '${relativeDay(date(nearest.value), day)} · ${pretty(date(nearest.value))}',
            ),
            onTap: () => open(3),
            trailing: const Icon(Icons.chevron_right),
          ),
        Panel([
          title('Как вы себя чувствуете?'),
          Wrap(
            spacing: 6,
            children: [
              for (final item in moods.entries)
                ChoiceChip(
                  label: Text(item.value),
                  selected: status == item.key,
                  onSelected: (v) => change(() {
                    if (v) {
                      j.feelings[key] = item.key;
                    } else {
                      j.feelings.remove(key);
                    }
                  }),
                ),
            ],
          ),
          if (j.guidance) ...[
            gap,
            Text(tip(status, r.phase)),
            if (status != null)
              Text(
                'По вашей отметке · только на устройстве',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
          if ((status == 'low_energy' || status == 'stomach_ache') &&
              !j.hiddenNotes.contains(key)) ...[
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    (j.notes.isEmpty ? messages : j.notes)[day
                            .difference(DateTime.utc(1900))
                            .inDays
                            .abs() %
                        (j.notes.isEmpty ? messages.length : j.notes.length)],
                    style: TextStyle(
                      color: c.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Скрыть до завтра',
                  onPressed: () => change(() => j.hiddenNotes.add(key)),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ],
          const Divider(height: 20),
          DiaryLink(j, day, change),
          if (changed || count > 0)
            Text(
              '${changed ? 'Запись сохранена' : 'Нет записи'} · Привычки $count/${j.routines.length}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ]),
        Habits(j, day, change),
        const Text('Прогноз приблизительный и не подходит для контрацепции.'),
      ],
    );
  }
}

class ForecastDetails extends StatelessWidget {
  const ForecastDetails(this.r, {super.key});
  final Rhythm r;
  @override
  Widget build(BuildContext context) {
    final p = Projection(r);
    if (r.paused || p.sample.length < 2 || r.next == null) {
      return const SizedBox.shrink();
    }
    final n = p.margin!;
    final d = r.next!;
    final checks = p.checks;
    return Panel([
      title('Насколько меняются даты'),
      Text('${p.variability} · по ${p.sample.length} циклам'),
      gap,
      Text(
        '${pretty(d.subtract(Duration(days: n)))} – ${pretty(d.add(Duration(days: n)))}',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      Text('Ориентир начала · ±$n дн. Это не гарантированный интервал.'),
      if (checks.isNotEmpty)
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Проверка на истории'),
          subtitle: Text(
            'Среднее отклонение: ${(checks.fold<int>(0, (v, c) => v + c.error.abs()) / checks.length).toStringAsFixed(1).replaceAll('.', ',')} дн. · дат: ${checks.length}',
          ),
          children: [
            const Text(
              'Расчёт заново с текущими настройками. Для каждой даты использованы только предыдущие циклы.',
            ),
            for (final check in checks)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${pretty(check.actual)} ${check.actual.year}'),
                subtitle: Text(
                  check.error == 0
                      ? 'Совпало'
                      : 'На ${check.error.abs()} дн. ${check.error > 0 ? 'позже' : 'раньше'} расчёта',
                ),
              ),
          ],
        ),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('Почему эти даты?'),
        children: [
          Text(
            'Средняя длина для календаря: ${r.average} дн. С большим весом последних записей: ${p.weighted} дн. Разница между самым коротким и длинным из последних циклов: ${p.spread} дн. Это оценка по прошлым данным, а не измеренная точность прогноза.',
          ),
        ],
      ),
    ]);
  }
}
