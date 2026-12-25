import 'trends.dart';

import 'package:material_ui/material_ui.dart';

import 'cycle.dart';
import 'journal.dart';
import 'planning.dart';
import 'style.dart';

class Calendar extends StatefulWidget {
  const Calendar(
    this.today,
    this.j,
    this.toggle, {
    super.key,
    this.month = false,
    this.onPlan,
  });
  final DateTime today;
  final Journal j;
  final ValueChanged<DateTime> toggle;
  final bool month;
  final ValueChanged<DateTime>? onPlan;
  @override
  State<Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<Calendar> {
  int offset = 0;
  @override
  Widget build(BuildContext context) {
    final t = widget.today;
    final m = widget.month;
    final rhythm = widget.j.rhythm(t);
    final window = rhythm.window;
    final plan = Projection(rhythm);
    final anchor = m
        ? DateTime.utc(t.year, t.month + offset)
        : t.add(Duration(days: 7 * offset));
    final first = anchor.subtract(Duration(days: anchor.weekday - 1));
    final end = m
        ? DateTime.utc(anchor.year, anchor.month + 1, 0)
        : first.add(const Duration(days: 6));
    final c = Theme.of(context).colorScheme;
    final label = m
        ? '${const ['Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь', 'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь'][anchor.month - 1]} ${anchor.year}'
        : offset == 0
        ? 'Эта неделя'
        : '${pretty(first)} – ${pretty(end)}';
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Назад',
              onPressed: () => setState(() => offset--),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              tooltip: 'Вперёд',
              onPressed: offset < (m ? 2 : 0)
                  ? () => setState(() => offset++)
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Row(
          children: [
            for (final name in ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'])
              Expanded(
                child: Center(
                  child: Text(name, style: const TextStyle(fontSize: 12)),
                ),
              ),
          ],
        ),
        for (int week = 0; week <= end.difference(first).inDays ~/ 7; week++)
          Row(
            children: List.generate(7, (i) {
              final d = first.add(Duration(days: i + week * 7));
              if (m && d.month != anchor.month) return const Spacer();
              final active = widget.j.days.contains(iso(d)),
                  future = d.isAfter(t);
              final hasEntry = widget.j.entries.containsKey(iso(d));
              final predicted = !active && plan.forecast(d);
              return Expanded(
                child: Semantics(
                  selected: active,
                  label:
                      '${pretty(d)}, ${d.year}${active ? ', отмечено' : ''}${predicted ? ', прогноз' : ''}${hasEntry ? ', есть запись' : ''}',
                  button: true,
                  child: InkWell(
                    onTap: future
                        ? widget.onPlan == null
                              ? null
                              : () => widget.onPlan!(d)
                        : () => widget.toggle(d),
                    child: Container(
                      alignment: Alignment.center,
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Container(
                        alignment: Alignment.center,
                        margin: const EdgeInsets.all(1),
                        padding: const EdgeInsets.only(top: 6, bottom: 3),
                        decoration: BoxDecoration(
                          color: active
                              ? c.primary
                              : predicted
                              ? c.secondaryContainer
                              : null,
                          borderRadius: BorderRadius.circular(20),
                          border: d == t
                              ? Border.all(color: c.primary, width: 2)
                              : null,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${d.day}',
                                style: TextStyle(
                                  color: active
                                      ? c.onPrimary
                                      : future
                                      ? c.outline
                                      : c.onSurface,
                                  fontWeight: d == t ? FontWeight.bold : null,
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Container(
                              width: hasEntry
                                  ? 5
                                  : predicted
                                  ? 12
                                  : 0,
                              height: 5,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(3),
                                color: active ? c.onPrimary : c.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        if (m)
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              Text('●  Месячные', style: TextStyle(color: c.primary)),
              if (window != null) const Text('━  Прогноз'),
              if (widget.j.entries.isNotEmpty) const Text('•  Дневник'),
            ],
          ),
        if (offset != 0)
          TextButton(
            onPressed: () => setState(() => offset = 0),
            child: const Text('К сегодняшней дате'),
          ),
        gap,
      ],
    );
  }
}

class Analysis extends StatelessWidget {
  const Analysis(this.r, this.exclude, {super.key});
  final Rhythm r;
  final ValueChanged<String> exclude;
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        RhythmSummary(r),
        if (r.periods.isNotEmpty)
          Panel([
            title('История'),
            const Text('Снимите отметку, чтобы не учитывать цикл в прогнозах.'),
            for (final p in r.periods)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${pretty(p.start)} ${p.start.year}'),
                subtitle: Text(
                  'Менструация: ${p.length} дн. · ${p.interval == 0 ? 'текущий цикл' : 'цикл ${p.interval} дн.'}',
                ),
                value: r.included(p),
                onChanged: (_) => exclude(iso(p.start)),
              ),
          ]),
      ],
    );
  }
}
