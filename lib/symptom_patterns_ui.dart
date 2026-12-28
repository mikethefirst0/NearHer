import 'dart:convert';

import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';
import 'style.dart';

import 'cycle.dart';
import 'diary.dart';
import 'discoveries.dart' show plural;
import 'journal.dart';
import 'symptom_patterns.dart';
import 'weekly.dart' show cycleDayOn, phaseOn;
import 'feel.dart';

const _markForms = ('отметка', 'отметки', 'отметок');
const _dayForms = ('день', 'дня', 'дней');

class SymptomPatternsPage extends StatefulWidget {
  const SymptomPatternsPage(this.j, this.today, this.change, {super.key});

  final Journal j;
  final DateTime today;
  final ValueChanged<VoidCallback> change;

  @override
  State<SymptomPatternsPage> createState() => _SymptomPatternsPageState();
}

class _SymptomPatternsPageState extends State<SymptomPatternsPage> {
  /// Number of days to count back; `null` means all time.
  int? _span;
  bool _saved = false;

  Journal get j => widget.j;

  Future<void> fillToday() async {
    final key = iso(widget.today);
    final before = jsonEncode(j.entries[key]);
    if (_saved) setState(() => _saved = false);
    await editDay(context, j, widget.today, widget.change);
    if (!mounted) return;
    setState(() => _saved = jsonEncode(j.entries[key]) != before);
  }

  Future<void> openDay(DateTime day) async {
    if (_saved) setState(() => _saved = false);
    final key = iso(day);
    final before = jsonEncode(j.entries[key]);
    await editDay(context, j, day, widget.change);
    if (!mounted) return;
    setState(() {});
    if (jsonEncode(j.entries[key]) == before) return;
    // The inline notice sits at the top, which may be off-screen while a day
    // is edited from an expanded tile, so an edit is confirmed by a snackbar.
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Запись сохранена')));
  }

  String _phaseName(String phase) => phases[phase] ?? phases['unknown']!;

  @override
  Widget build(BuildContext context) {
    final all = SymptomPatterns(j, widget.today);
    final patterns = _span == null
        ? all
        : SymptomPatterns(j, widget.today, span: _span);
    final rhythm = j.rhythm(civil(widget.today));
    return Scaffold(
      appBar: AppBar(title: const Text('Паттерны симптомов')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 590),
            child: ListView(
              key: const ValueKey('patterns-scroll'),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              children: [
                _spanChips(),
                gap,
                if (all.empty)
                  _emptyAll(context)
                else if (patterns.empty)
                  _emptyPeriod(context)
                else ...[
                  FilledButton.icon(
                    key: const ValueKey('patterns-fill'),
                    onPressed: fillToday,
                    icon: const Icon(Icons.edit_calendar_outlined),
                    label: const Text('Записать сегодняшний день'),
                  ),
                  if (_saved) _savedNotice(context),
                  gap,
                  _summary(context, patterns),
                  if (!patterns.hasPhaseContext) ...[
                    _noPhasesHint(context),
                    gap,
                  ],
                  if (patterns.phaseNotes.isNotEmpty) ...[
                    _phaseOverview(context, patterns),
                    gap,
                  ],
                  for (final pattern in patterns.symptoms)
                    _patternTile(context, pattern, rhythm),
                  const Text(
                    'Паттерны собраны по вашим записям на этом устройстве. Совпадение с фазой не доказывает причину симптома и не заменяет консультацию врача.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _spanChips() {
    const options = <(String, int?, String)>[
      ('За 90 дней', 90, 'patterns-span-90'),
      ('За 6 месяцев', 180, 'patterns-span-180'),
      ('Всё время', null, 'patterns-span-all'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final (label, span, key) in options)
          ChoiceChip(
            key: ValueKey(key),
            materialTapTargetSize: MaterialTapTargetSize.padded,
            label: Text(label),
            selected: _span == span,
            onSelected: Feel.tick(
              (_) => setState(() {
                _span = span;
                _saved = false;
              }),
            ),
          ),
      ],
    );
  }

  Widget _savedNotice(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Row(
          children: [
            Icon(Icons.check_circle_outline, size: 20, color: c.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Запись сохранена',
                key: const ValueKey('patterns-saved'),
                style: TextStyle(color: c.primary, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emptyAll(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Panel(tint: true, [
      Center(child: Icon(Icons.insights_outlined, size: 44, color: c.primary)),
      gap,
      title('Пока нет отметок симптомов'),
      const Text(
        'Отмечайте симптомы в дневнике — усталость, головную боль, спазмы, боль или настроение. Здесь будет видно, в какие фазы цикла они чаще появляются.',
      ),
      gap,
      FilledButton.icon(
        key: const ValueKey('patterns-fill'),
        onPressed: fillToday,
        icon: const Icon(Icons.edit_calendar_outlined),
        label: const Text('Заполнить сегодняшний день'),
      ),
      if (_saved) _savedNotice(context),
    ]);
  }

  Widget _emptyPeriod(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Panel(tint: true, [
      Center(
        child: Icon(Icons.filter_alt_off_outlined, size: 44, color: c.primary),
      ),
      gap,
      title('За этот период отметок симптомов нет'),
      const Text(
        'Записи с симптомами есть, но не в выбранном периоде. Покажите всё время или выберите другой период.',
      ),
      gap,
      FilledButton(
        key: const ValueKey('patterns-show-all'),
        onPressed: () => setState(() => _span = null),
        child: const Text('Показать всё время'),
      ),
    ]);
  }

  Widget _summary(BuildContext context, SymptomPatterns patterns) {
    return Panel(tint: true, [
      title('Наблюдения по фазам'),
      Text(
        '${patterns.markedTotal} ${plural(patterns.markedTotal, _markForms)} · ${patterns.daysWithSymptoms} ${plural(patterns.daysWithSymptoms, _dayForms)}',
        key: const ValueKey('patterns-summary'),
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 8),
      Text('Дней с известной фазой цикла: ${patterns.daysWithPhase}'),
      const SizedBox(height: 8),
      const Text(
        'Для каждого симптома считаются только дни, где он отмечен. Пропуски в дневнике не считаются отсутствием симптома.',
      ),
    ]);
  }

  Widget _noPhasesHint(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Panel([
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, color: c.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Фазы пока не определены',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Чтобы увидеть связь симптомов с фазами цикла, отмечайте дни менструации в календаре и заполняйте дневник.',
                ),
              ],
            ),
          ),
        ],
      ),
    ]);
  }

  Widget _phaseOverview(BuildContext context, SymptomPatterns patterns) {
    final c = Theme.of(context).colorScheme;
    return Panel([
      title('Что видно по фазам'),
      for (final note in patterns.phaseNotes)
        Padding(
          key: ValueKey('pattern-note-${note.phase}'),
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _phaseName(note.phase),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              for (final (label, count) in note.items)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(label)),
                      const SizedBox(width: 8),
                      Text(
                        '$count дн.',
                        style: TextStyle(
                          color: c.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      const Text('Это только ваши отметки за выбранный период, а не диагноз.'),
    ]);
  }

  Widget _patternSubtitle(SymptomPattern pattern) {
    final tops = pattern.topPhases;
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text('${pattern.total} ${plural(pattern.total, _dayForms)}'),
        if (tops.isEmpty)
          const Text('· фазы пока не определены')
        else if (tops.length == 1)
          if (pattern.total == 1)
            Text(_phaseName(tops.first))
          else
            Text('· чаще в фазе: ${_phaseName(tops.first)}')
        else
          Text('· поровну: ${tops.map(_phaseName).join(', ')}'),
      ],
    );
  }

  Widget _patternTile(
    BuildContext context,
    SymptomPattern pattern,
    Rhythm rhythm,
  ) {
    final breakdown = [
      ...symptomPhaseKeys,
      if (pattern.countIn('unknown') > 0) 'unknown',
    ].where((phase) => pattern.countIn(phase) > 0).toList();
    return Panel([
      ExpansionTile(
        key: ValueKey('pattern-${pattern.id}'),
        tilePadding: EdgeInsets.zero,
        shape: const Border(),
        collapsedShape: const Border(),
        // Stretch children so day rows span the tile and line up with its title.
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        title: Text(
          pattern.label,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: _patternSubtitle(pattern),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Column(
              children: [
                for (final phase in breakdown)
                  Padding(
                    key: ValueKey('pattern-${pattern.id}-phase-$phase'),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: Text(_phaseName(phase))),
                        const SizedBox(width: 8),
                        Text(
                          '${pattern.countIn(phase)} дн.',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 12),
          for (final day in pattern.allDays.reversed)
            _dayRow(context, pattern, day, rhythm),
        ],
      ),
    ]);
  }

  Widget _dayRow(
    BuildContext context,
    SymptomPattern pattern,
    DateTime day,
    Rhythm rhythm,
  ) {
    final c = Theme.of(context).colorScheme;
    final isoDay = iso(day);
    final n = cycleDayOn(day, rhythm);
    final phase = _phaseName(phaseOn(day, rhythm));
    return InkWell(
      key: ValueKey('pattern-day-${pattern.id}-$isoDay'),
      onTap: () => openDay(day),
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                displayDay(isoDay),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Text(
                n != null ? 'День цикла $n · $phase' : phase,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: c.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
