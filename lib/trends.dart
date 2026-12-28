import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'cycle.dart';
import 'journal.dart';
import 'diary.dart';
import 'style.dart';
import 'handbook.dart';
import 'feel.dart';

class Observations {
  final symptoms = <String, List<DateTime>>{};
  final sleep = <int>[];
  final tags = <String, List<DateTime>>{};
  int? get meanSleep => sleep.isEmpty
      ? null
      : (sleep.reduce((a, b) => a + b) / sleep.length).round();
  final painDays = <DateTime>[], moodDays = <DateTime>[];
  final List<(DateTime, double)> temps = [];
  int pain = 0, mood = 0, days = 0;
  int painRecords = 0, moodRecords = 0;
  Observations(Journal j, DateTime end, {int span = 30}) {
    for (final key in j.entries.keys.toList()..sort()) {
      final d = date(key);
      final diff = civil(end).difference(d).inDays;
      if (diff < 0 || diff >= span) continue;
      final e = j.entries[key]!;
      for (final sign in List<String>.from(e['pms'] ?? [])) {
        symptoms.putIfAbsent('ПМС · ${pmsSigns[sign]}', () => []).add(d);
      }
      if (e['flow'] != null) {
        symptoms
            .putIfAbsent('Выделения · ${flowNames[e['flow']]}', () => [])
            .add(d);
      }
      if (e['sleepMinutes'] != null) sleep.add(e['sleepMinutes']);
      for (final tag in List<String>.from(e['tags'] ?? [])) {
        tags.putIfAbsent(tag.toLowerCase(), () => []).add(d);
      }
      days++;
      if (e['pain'] != null) painRecords++;
      if (e['mood'] != null) moodRecords++;
      if ((e['pain'] ?? 0) >= 4) {
        pain++;
        painDays.add(d);
      }
      if ((e['mood'] ?? 6) <= 2) {
        mood++;
        moodDays.add(d);
      }
      if (e['temperature'] != null) {
        temps.add((d, (e['temperature'] as num).toDouble()));
      }
    }
  }
  double mean(Iterable<(DateTime, double)> rows) =>
      rows.fold<double>(0, (s, e) => s + e.$2) / rows.length;
  double? get baseline =>
      temps.length < 6 ? null : mean(temps.skip(temps.length - 6).take(3));
  double? get delta =>
      baseline == null ? null : mean(temps.skip(temps.length - 3)) - baseline!;
  bool get shift =>
      baseline != null &&
      temps.skip(temps.length - 3).every((t) => t.$2 >= baseline! + .2 - 1e-8);
}

class PeriodPair {
  final int span;
  final DateTime end;
  final Observations now, before;
  PeriodPair(Journal j, DateTime day, this.span)
    : end = civil(day),
      now = Observations(j, day, span: span),
      before = Observations(
        j,
        civil(day).subtract(Duration(days: span)),
        span: span,
      );
  int get minimum => (span + 1) ~/ 2;
  bool comparable(int a, int b) => a >= minimum && b >= minimum;
  String range(int offset) {
    final last = end.subtract(Duration(days: offset * span));
    final first = last.subtract(Duration(days: span - 1));
    String short(DateTime d) =>
        '${d.day}.${d.month.toString().padLeft(2, "0")}${first.year == last.year ? "" : ".${d.year}"}';
    return '${short(first)} – ${short(last)}';
  }
}

class Trends extends StatefulWidget {
  const Trends(this.j, this.today, {super.key, this.change});
  final ValueChanged<VoidCallback>? change;
  final Journal j;
  final DateTime today;
  @override
  State<Trends> createState() => _TrendsState();
}

class _TrendsState extends State<Trends> {
  int span = 30;
  @override
  Widget build(BuildContext context) {
    final pair = PeriodPair(widget.j, widget.today, span);
    final o = pair.now, prev = pair.before;
    final c = Theme.of(context).colorScheme;
    final series = o.temps.reversed.take(7).toList().reversed.toList();
    return Panel([
      helpTitle('Самочувствие', HelpSection.stats, 'Сравнения и графики'),
      Wrap(
        spacing: 8,
        children: [
          for (final n in [7, 30, 90])
            ChoiceChip(
              label: Text('$n дней'),
              selected: span == n,
              onSelected: Feel.tick((_) => setState(() => span = n)),
            ),
        ],
      ),
      gap,
      for (final i in [0, 1])
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 6,
            children: [
              Text(
                pair.range(i),
                style: TextStyle(
                  fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
              Text('Записи: ${i == 0 ? o.days : prev.days} из $span'),
            ],
          ),
        ),
      if (o.days == 0 && prev.days == 0)
        const Text('За оба периода нет записей. Добавьте их в дневник.')
      else ...[
        for (final item in [
          (
            'Боль 4–5',
            'pain',
            o.painDays,
            o.painRecords,
            prev.painDays,
            prev.painRecords,
          ),
          (
            'Настроение 1–2',
            'mood',
            o.moodDays,
            o.moodRecords,
            prev.moodDays,
            prev.moodRecords,
          ),
        ])
          if (item.$4 + item.$6 > 0) ...[
            const Divider(height: 24),
            Text(
              item.$1,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            for (final row in [
              ('Сейчас', item.$3, item.$4, c.primary),
              ('Ранее', item.$5, item.$6, c.outline),
            ]) ...[
              const SizedBox(height: 8),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 6,
                children: [
                  Text(row.$1),
                  Text(
                    row.$3 == 0
                        ? 'Нет отметок'
                        : '${row.$2.length} из ${row.$3} дн.${pair.comparable(item.$4, item.$6) ? "  ·  ${(row.$2.length * 100 / row.$3).round()}%" : ""}',
                  ),
                ],
              ),
              if (pair.comparable(item.$4, item.$6)) ...[
                const SizedBox(height: 5),
                TweenAnimationBuilder<double>(
                  duration: Duration(
                    milliseconds: MediaQuery.disableAnimationsOf(context)
                        ? 0
                        : 270,
                  ),
                  curve: Curves.easeOut,
                  tween: Tween(end: row.$2.length / row.$3),
                  builder: (_, value, _) => LinearProgressIndicator(
                    value: value,
                    color: row.$4,
                    minHeight: 7,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ],
            ],
            if (!pair.comparable(item.$4, item.$6))
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Text(
                  'Для сравнения в процентах нужно хотя бы ${pair.minimum} отметок в каждом периоде.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            if (item.$3.isNotEmpty || item.$5.isNotEmpty)
              ExpansionTile(
                key: ValueKey('${item.$2}-$span'),
                tilePadding: EdgeInsets.zero,
                title: Text(
                  'Дни с такими оценками · ${item.$3.length + item.$5.length}',
                  style: TextStyle(color: c.primary, fontSize: 14),
                ),
                children: [
                  for (final d in [...item.$3.reversed, ...item.$5.reversed])
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(iso(d).split('-').reversed.join('.')),
                      trailing: Text(
                        '${widget.j.entries[iso(d)]![item.$2]} / 5',
                      ),
                      onTap: widget.change == null
                          ? null
                          : () => editDay(context, widget.j, d, widget.change!),
                    ),
                ],
              ),
          ],
        gap,
        const Text(
          'Для каждого показателя учитываются только дни с его оценкой. Пропуски не считаются нулями.',
        ),
        if (o.symptoms.isNotEmpty || prev.symptoms.isNotEmpty) ...[
          const Divider(height: 28),
          title('ПМС и выделения'),
          const Text('Дни с отметками, без оценки пропущенных дней.'),
          for (final key in {...o.symptoms.keys, ...prev.symptoms.keys})
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: Text(key),
              subtitle: Text(
                'Сейчас: ${o.symptoms[key]?.length ?? 0} дн. · Ранее: ${prev.symptoms[key]?.length ?? 0} дн.',
              ),
              children: [
                for (final d in [
                  ...?o.symptoms[key]?.reversed,
                  ...?prev.symptoms[key]?.reversed,
                ])
                  ListTile(
                    title: Text(iso(d).split('-').reversed.join('.')),
                    onTap: widget.change == null
                        ? null
                        : () => editDay(context, widget.j, d, widget.change!),
                  ),
              ],
            ),
        ],
        if (o.meanSleep != null || prev.meanSleep != null) ...[
          const Divider(height: 28),
          title('Средняя длительность сна'),
          for (final pair in [('Сейчас', o), ('Ранее', prev)])
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                children: [
                  Text(pair.$1),
                  Text(
                    pair.$2.meanSleep == null
                        ? 'Нет отметок'
                        : '${durationLabel(pair.$2.meanSleep!)} · ${pair.$2.sleep.length} дн.',
                  ),
                ],
              ),
            ),
        ],
        if (o.tags.isNotEmpty) ...[
          const Divider(height: 28),
          title('Мои метки'),
          for (final tag
              in o.tags.keys.toList()..sort(
                (a, b) => o.tags[b]!.length.compareTo(o.tags[a]!.length),
              ))
            ExpansionTile(
              key: ValueKey('tag-$span-$tag'),
              tilePadding: EdgeInsets.zero,
              title: Plain(tag),
              subtitle: Text(
                'Сейчас: ${o.tags[tag]!.length} дн. · Ранее: ${prev.tags[tag]?.length ?? 0} дн.',
              ),
              children: [
                for (final d in o.tags[tag]!.reversed)
                  ListTile(
                    title: Text(iso(d).split('-').reversed.join('.')),
                    onTap: widget.change == null
                        ? null
                        : () => editDay(context, widget.j, d, widget.change!),
                  ),
              ],
            ),
        ],
        if (series.isNotEmpty) ...[
          const Divider(height: 32),
          title('Базальная температура'),
          Text('Последнее измерение · ${pretty(series.last.$1)}'),
          Text(
            '${decimal(series.last.$2)} °C',
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(color: c.primary, fontWeight: FontWeight.w600),
          ),
          gap,
          for (final point in series)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: Text(
                      '${point.$1.day}.${point.$1.month.toString().padLeft(2, '0')}',
                    ),
                  ),
                  Expanded(
                    flex: 5,
                    child: LinearProgressIndicator(
                      value: ((point.$2 - 35) / 5).clamp(0, 1),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(decimal(point.$2), textAlign: TextAlign.end),
                  ),
                ],
              ),
            ),
          gap,
          Text(
            o.delta == null
                ? 'Для сравнения нужны шесть измерений.'
                : 'Среднее последних трёх измерений относительно предыдущих трёх: ${o.delta! > 0 ? '+' : ''}${decimal(o.delta!)} °C.',
          ),
          if (o.shift)
            const Text(
              'Все три значения выше прежнего среднего минимум на 0,2 °C. Это не подтверждает овуляцию.',
            ),
        ],
      ],
    ]);
  }
}

class RhythmSummary extends StatelessWidget {
  const RhythmSummary(this.r, {super.key});
  final Rhythm r;
  @override
  Widget build(BuildContext context) {
    final lengths = r.lengths;
    if (r.typical == null) {
      return Panel([
        helpTitle('Ваш ритм', HelpSection.stats, 'Расчёт цикла'),
        Text('Для оценки нужно ещё завершённых циклов: ${3 - lengths.length}.'),
        gap,
        LinearProgressIndicator(
          value: lengths.length / 3,
          minHeight: 6,
          borderRadius: BorderRadius.circular(6),
        ),
      ], tint: true);
    }
    final spread = lengths.last - lengths.first;
    final c = Theme.of(context).colorScheme;
    return Panel([
      helpTitle('Типичный цикл', HelpSection.stats, 'Расчёт цикла'),
      Text(
        '${r.typical} дн.',
        style: Theme.of(context).textTheme.displaySmall?.copyWith(
          color: c.onPrimaryContainer,
          fontWeight: FontWeight.w700,
        ),
      ),
      Text('Завершённых циклов в расчёте: ${lengths.length}'),
      const Divider(height: 28),
      Wrap(
        spacing: 22,
        runSpacing: 12,
        children: [
          for (final pair in [
            ('Менструация', '${r.typicalPeriod} дн.'),
            ('Диапазон', '${lengths.first}–${lengths.last} дн.'),
            ('Разброс', '$spread дн.'),
          ])
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(pair.$1),
                Text(
                  pair.$2,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
        ],
      ),
      gap,
      Text(r.regularity),
      gap,
      for (final p in r.history.take(6))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              Expanded(flex: 4, child: Text(pretty(p.start))),
              Expanded(
                flex: 6,
                child: LinearProgressIndicator(
                  value: p.interval / lengths.last,
                  minHeight: 9,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              Text('    ${p.interval}'),
            ],
          ),
        ),
      gap,
      const Text('Оценка по вашей истории, не диагноз.'),
    ], tint: true);
  }
}
