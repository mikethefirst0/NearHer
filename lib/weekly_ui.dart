import 'dart:convert';

import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';
import 'style.dart';

import 'cycle.dart';
import 'diary.dart';
import 'discoveries.dart' show plural;
import 'ferritin_ui.dart' show controlPhrase;
import 'journal.dart';
import 'weekly.dart';
import 'feel.dart';

class WeeklyPage extends StatefulWidget {
  const WeeklyPage(this.j, this.today, this.change, {super.key});

  final Journal j;
  final DateTime today;
  final ValueChanged<VoidCallback> change;

  @override
  State<WeeklyPage> createState() => _WeeklyPageState();
}

class _WeeklyPageState extends State<WeeklyPage> {
  int offset = 0;
  bool saved = false;

  Future<void> fillToday() async {
    final key = iso(widget.today);
    final before = jsonEncode(widget.j.entries[key]);
    if (saved) setState(() => saved = false);
    await editDay(context, widget.j, widget.today, widget.change, quick: true);
    if (!mounted) return;
    setState(() {
      saved = jsonEncode(widget.j.entries[key]) != before;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = WeeklySummary(
      widget.j,
      widget.j.rhythm(widget.today),
      widget.today,
      offset: offset,
    );
    final tips = weeklySuggestions(s);
    final controlDays = s.ferritinControl?.difference(s.today).inDays;
    final showControl = offset == 0 && controlDays != null && controlDays <= 7;
    return Scaffold(
      appBar: AppBar(title: const Text('Недельный обзор')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 590),
            child: ListView(
              key: const ValueKey('weekly-scroll'),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    ChoiceChip(
                      key: const ValueKey('weekly-offset-0'),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      label: const Text('Эта неделя'),
                      selected: offset == 0,
                      onSelected: Feel.tick(
                        (_) => setState(() {
                          offset = 0;
                          saved = false;
                        }),
                      ),
                    ),
                    ChoiceChip(
                      key: const ValueKey('weekly-offset-1'),
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      label: const Text('Прошлая неделя'),
                      selected: offset == 1,
                      onSelected: Feel.tick(
                        (_) => setState(() {
                          offset = 1;
                          saved = false;
                        }),
                      ),
                    ),
                  ],
                ),
                gap,
                Text(
                  '${displayDay(iso(s.start))} – ${displayDay(iso(s.end))}',
                  key: const ValueKey('weekly-range'),
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                if (s.empty)
                  _empty(context)
                else ...[
                  if (offset == 0) ...[
                    FilledButton.icon(
                      key: const ValueKey('weekly-fill'),
                      onPressed: fillToday,
                      icon: const Icon(Icons.edit_calendar_outlined),
                      label: const Text('Записать сегодняшний день'),
                    ),
                    if (saved) _savedNotice(context),
                    gap,
                  ],
                  _overview(context, s),
                  _wellbeing(context, s),
                  _cycle(context, s),
                  if (tips.isNotEmpty) _tips(tips),
                  if (showControl) _reminder(context, s, controlDays),
                  const Text(
                    'Обзор собран по вашим записям на этом устройстве. Это не диагноз и не оценка.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _fact(
    BuildContext context,
    String label,
    String value, {
    Key? key,
    (num, String Function(double))? count,
  }) {
    const bold = TextStyle(fontWeight: FontWeight.w600);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 8,
        runSpacing: 2,
        children: [
          Text(label),
          if (count == null)
            Text(value, key: key, style: bold)
          else
            CountUp(count.$1, count.$2, textKey: key, style: bold),
        ],
      ),
    );
  }

  Widget _savedNotice(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, size: 20, color: c.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Запись сохранена',
              key: const ValueKey('weekly-saved'),
              style: TextStyle(color: c.primary, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _empty(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Panel([
      Center(
        child: Icon(
          Icons.calendar_view_week_outlined,
          size: 44,
          color: c.primary,
        ),
      ),
      gap,
      title(
        offset == 0
            ? 'Пока нет записей за эту неделю'
            : 'За прошлую неделю записей нет',
      ),
      const Text(
        'Обзор собирается из дневника: самочувствие, сон, привычки и отметки цикла. Достаточно пары записей.',
      ),
      gap,
      if (offset == 0)
        FilledButton.icon(
          key: const ValueKey('weekly-fill'),
          onPressed: fillToday,
          icon: const Icon(Icons.edit_calendar_outlined),
          label: const Text('Заполнить сегодняшний день'),
        )
      else
        FilledButton.icon(
          key: const ValueKey('weekly-back-current'),
          onPressed: () => setState(() => offset = 0),
          icon: const Icon(Icons.today_outlined),
          label: const Text('Показать эту неделю'),
        ),
    ], tint: true);
  }

  Widget _overview(BuildContext context, WeeklySummary s) {
    final j = widget.j;
    return Panel([
      title('Неделя в деталях'),
      _fact(
        context,
        'Дневник',
        '',
        key: const ValueKey('weekly-records'),
        count: (s.records, (v) => '${v.round()} из ${s.elapsed} дн.'),
      ),
      if (s.sleepMean != null)
        _fact(
          context,
          'Сон',
          '',
          key: const ValueKey('weekly-sleep'),
          count: (
            s.sleepMean!,
            (v) => '${durationLabel(v.round())} · ${s.sleep.length} дн.',
          ),
        )
      else
        _fact(context, 'Сон', 'нет данных'),
      if (s.sleepDelta != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            s.sleepDelta! > 0
                ? 'На ${durationLabel(s.sleepDelta!)} больше, чем неделей раньше'
                : s.sleepDelta! < 0
                ? 'На ${durationLabel(-s.sleepDelta!)} меньше, чем неделей раньше'
                : 'Столько же, сколько неделей раньше',
            key: const ValueKey('weekly-sleep-delta'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      if (s.periodDays > 0)
        _fact(context, 'Менструация', '${s.periodDays} дн. отмечено'),
      if (j.routines.isNotEmpty || s.habitsDone > 0)
        _fact(
          context,
          'Привычки',
          '',
          key: const ValueKey('weekly-habits'),
          count: (
            s.habitsDone,
            (v) =>
                '${v.round()} ${plural(v.round(), ('отметка', 'отметки', 'отметок'))}',
          ),
        ),
    ], tint: true);
  }

  Widget _group(
    BuildContext context,
    String heading,
    List<(String, int)> items, {
    bool userText = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(heading, style: Theme.of(context).textTheme.labelLarge),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final item in items)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Wrap(
                    spacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (userText) Plain(item.$1) else Text(item.$1),
                      Text('· ${item.$2} дн.'),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _wellbeing(BuildContext context, WeeklySummary s) {
    return Panel([
      title('Самочувствие'),
      if (s.painMarked > 0) ...[
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            'Боль: в среднем ${comma(s.painMean!.toStringAsFixed(1))} из 5 · ${s.painMarked} дн.',
            key: const ValueKey('weekly-pain'),
          ),
        ),
        if (s.strongPainDays > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'Сильная боль (4–5): ${s.strongPainDays} дн.',
              key: const ValueKey('weekly-strong-pain'),
            ),
          ),
      ],
      if (s.moodMarked > 0) ...[
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(
            'Настроение: в среднем ${comma(s.moodMean!.toStringAsFixed(1))} из 5 · ${s.moodMarked} дн.',
            key: const ValueKey('weekly-mood'),
          ),
        ),
        if (s.lowMoodDays > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              'Настроение 1–2: ${s.lowMoodDays} дн.',
              key: const ValueKey('weekly-low-mood'),
            ),
          ),
      ],
      if (s.painMarked == 0 && s.moodMarked == 0)
        const Text('Оценок боли и настроения на этой неделе нет.'),
      if (s.symptoms.isNotEmpty) _group(context, 'Симптомы ПМС', s.symptoms),
      if (s.feelings.isNotEmpty) _group(context, 'Настроение дня', s.feelings),
      if (s.tags.isNotEmpty)
        _group(context, 'Мои метки', s.tags, userText: true),
    ]);
  }

  Widget _cycle(BuildContext context, WeeklySummary s) {
    return Panel([
      title('Цикл'),
      if (s.cycleRanges.isEmpty)
        const Text(
          'Отметьте менструацию в календаре, чтобы видеть день цикла и фазу.',
        )
      else ...[
        Text(
          _cycleDaysLabel(s.cycleRanges),
          key: const ValueKey('weekly-cycle-days'),
        ),
        const SizedBox(height: 4),
        Text(
          'Фаза: ${phases[s.focusPhase] ?? phases['unknown']}',
          key: const ValueKey('weekly-phase'),
        ),
      ],
      if (s.offset == 0) ...[
        const SizedBox(height: 8),
        if (s.nextPeriod == null)
          const Text('Прогноз пока недоступен.')
        else if (s.daysToNext! < 0)
          Text(
            'Прогнозная дата уже прошла: ${displayDay(iso(s.nextPeriod!))}.',
            key: const ValueKey('weekly-forecast'),
          )
        else if (s.daysToNext! == 0)
          const Text(
            'По прогнозу месячные сегодня.',
            key: ValueKey('weekly-forecast'),
          )
        else
          Text(
            'По прогнозу месячные: ${displayDay(iso(s.nextPeriod!))}, через ${s.daysToNext} дн.',
            key: const ValueKey('weekly-forecast'),
          ),
      ],
      const SizedBox(height: 8),
      const Text(
        'Фаза и дата — расчётные ориентиры по вашим отметкам, не диагноз и не способ контрацепции.',
      ),
    ]);
  }

  Widget _tips(List<String> tips) {
    return Panel([
      title('Что может поддержать'),
      for (final tip in tips)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('•  '),
              Expanded(child: Text(tip)),
            ],
          ),
        ),
    ]);
  }

  String _cycleDaysLabel(List<(int, int)> ranges) {
    if (ranges.length == 1) {
      final (a, b) = ranges.first;
      return a == b ? 'День цикла: $a' : 'Дни цикла на этой неделе: $a–$b';
    }
    final parts = [for (final (a, b) in ranges) a == b ? '$a' : '$a–$b'];
    return 'Дни цикла: ${parts.join(', ')}';
  }

  Widget _reminder(BuildContext context, WeeklySummary s, int? days) {
    final c = Theme.of(context).colorScheme;
    return Panel([
      title('Напоминания'),
      Text(
        'Контрольный анализ ферритина: ${displayDay(iso(s.ferritinControl!))} · ${controlPhrase(days)}',
        key: const ValueKey('weekly-ferritin'),
        style: TextStyle(color: c.primary, fontWeight: FontWeight.w600),
      ),
    ]);
  }
}
