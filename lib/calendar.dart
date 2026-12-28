import 'trends.dart';

import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'handbook.dart';

import 'cycle.dart';
import 'journal.dart';
import 'day_signals.dart';
import 'fertility.dart';

import 'style.dart';
import 'feel.dart';

class PeriodDraft {
  final DateTime today;
  final Set<String> original, days;
  DateTime? start, seed;
  bool range = false, capped = false;
  PeriodDraft(Set<String> source, this.today)
    : original = Set.of(source),
      days = Set.of(source);
  Set<String> get added => days.difference(original);
  Set<String> get removed => original.difference(days);
  void mode(bool value) {
    range = value;
    start = null;
    capped = false;
  }

  void tap(DateTime day) {
    if (day.isAfter(today)) return;
    seed = day;
    capped = false;
    if (!range) {
      if (!days.remove(iso(day))) days.add(iso(day));
    } else if (start == null) {
      start = day;
    } else {
      final first = day.isBefore(start!) ? day : start!;
      final count = day.difference(start!).inDays.abs() + 1;
      fill(first, count);
    }
  }

  void fill(DateTime from, int count) {
    if (from.isAfter(today) || count <= 0) return;
    final n = count.clamp(1, 14).clamp(1, today.difference(from).inDays + 1);
    capped = n < count;
    for (int i = 0; i < n; i++) {
      days.add(iso(from.add(Duration(days: i))));
    }
    start = null;
    seed = from;
  }

  void sweep(DateTime a, DateTime b) {
    if (a.isAfter(today)) return;
    final delta = b.difference(a).inDays.clamp(-13, 13);
    final stop = a.add(Duration(days: delta));
    final lo = stop.isBefore(a) ? stop : a;
    final hi = stop.isAfter(today)
        ? today
        : stop.isAfter(a)
        ? stop
        : a;
    final keys = List.generate(
      hi.difference(lo).inDays + 1,
      (i) => iso(lo.add(Duration(days: i))),
    );
    if (keys.every(days.contains)) {
      days.removeAll(keys);
    } else {
      days.addAll(keys);
    }
    start = null;
    seed = null;
    capped = b.difference(a).inDays.abs() > 13 || b.isAfter(today);
  }
}

class PeriodEditor extends StatefulWidget {
  const PeriodEditor(this.j, this.today, this.focus, {super.key});
  final Journal j;
  final DateTime today, focus;
  @override
  State<PeriodEditor> createState() => _PeriodEditorState();
}

class _PeriodEditorState extends State<PeriodEditor> {
  late final draft = PeriodDraft(widget.j.days, widget.today);
  @override
  Widget build(BuildContext context) {
    final added = draft.added.length, removed = draft.removed.length;
    final span = widget.j.rhythm(widget.today).markingDays.clamp(2, 10);
    final source = draft.start ?? draft.seed;
    final available = source == null
        ? 0
        : span.clamp(1, widget.today.difference(source).inDays + 1);
    final canFill =
        source != null &&
        List.generate(
          available,
          (i) => iso(source.add(Duration(days: i))),
        ).any((k) => !draft.days.contains(k));
    final dirty = added + removed > 0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Отметки цикла'),
        actions: const [HelpButton(HelpSection.calendar)],
        leading: IconButton(
          tooltip: tr('Отмена'),
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final option in [
                      (false, 'По дням'),
                      (true, 'Диапазон'),
                    ])
                      ChoiceChip(
                        label: Text(option.$2),
                        selected: draft.range == option.$1,
                        onSelected: Feel.tick(
                          (_) => setState(() => draft.mode(option.$1)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  !draft.range
                      ? 'Касание добавляет или снимает отметку.'
                      : draft.start == null
                      ? 'Выберите первую и последнюю даты. До 14 дней за раз.'
                      : 'От ${pretty(draft.start!)}. Выберите вторую дату.',
                ),
                Calendar(
                  widget.today,
                  widget.j,
                  (day) => setState(() => draft.tap(day)),
                  month: true,
                  draft: draft,
                  onSweep: (selection) => setState(() {
                    draft.days
                      ..clear()
                      ..addAll(selection.days);
                    draft.capped = selection.capped;
                    draft.start = null;
                    draft.seed = null;
                  }),
                  focus: widget.focus,
                ),
                if (canFill)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.date_range_outlined),
                    onPressed: () =>
                        setState(() => draft.fill(source, available)),
                    label: Text('Отметить $available дн. с ${pretty(source)}'),
                  ),
                if (draft.capped)
                  const Text(
                    'Добавлены только доступные дни: не более 14 и не позже сегодняшней даты.',
                  ),
                if (dirty)
                  TextButton(
                    onPressed: () => setState(() {
                      draft.days
                        ..clear()
                        ..addAll(draft.original);
                      draft.seed = null;
                      draft.mode(draft.range);
                    }),
                    child: const Text('Сбросить изменения'),
                  ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Добавится: $added   ·   Снимется: $removed'),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: dirty && draft.start == null
                    ? () => Navigator.pop(context, draft)
                    : null,
                child: const Text('Сохранить даты'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class Calendar extends StatefulWidget {
  const Calendar(
    this.today,
    this.j,
    this.toggle, {
    super.key,
    this.month = false,
    this.practice = false,
    this.onPlan,
    this.onEdit,
    this.onBatch,
    this.onMonth,
    this.onSweep,
    this.draft,
    this.focus,
  });
  final DateTime today;
  final Journal j;
  final ValueChanged<DateTime> toggle;
  final bool month;
  final bool practice;
  final ValueChanged<DateTime>? onPlan;
  final ValueChanged<DateTime>? onEdit, onBatch;
  final ValueChanged<DateTime>? onMonth;
  final ValueChanged<PeriodDraft>? onSweep;
  final PeriodDraft? draft;
  final DateTime? focus;
  @override
  State<Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<Calendar> {
  final cells = List.generate(42, (_) => GlobalKey());
  DateTime? origin, endpoint;
  bool moved = false;
  void drag(Offset point, DateTime first, DateTime anchor) {
    final a = origin;
    if (a == null) return;
    for (var i = 0; i < cells.length; i++) {
      final box = cells[i].currentContext?.findRenderObject() as RenderBox?;
      if (box == null ||
          !box.hasSize ||
          !box.size.contains(box.globalToLocal(point))) {
        continue;
      }
      final target = first.add(Duration(days: i));
      if (widget.month && target.month != anchor.month) return;
      final bounded = target.isAfter(widget.today) ? widget.today : target;
      final b = a.add(
        Duration(days: bounded.difference(a).inDays.clamp(-13, 13)),
      );
      if (target != a) moved = true;
      if (b != endpoint) setState(() => endpoint = b);
      return;
    }
  }

  void finish({bool cancel = false}) {
    final a = origin, b = endpoint, wasMoved = moved;
    setState(() {
      origin = null;
      endpoint = null;
      moved = false;
    });
    if (cancel || a == null || b == null) return;
    if (!wasMoved) {
      widget.onEdit?.call(a);
      return;
    }
    if (a == b) return;
    widget.onSweep?.call(
      PeriodDraft(widget.draft?.days ?? widget.j.days, widget.today)
        ..sweep(a, b),
    );
  }

  double distance = 0;
  int direction = 0;
  late int offset = widget.focus == null
      ? 0
      : (widget.focus!.year - widget.today.year) * 12 +
            widget.focus!.month -
            widget.today.month;
  @override
  Widget build(BuildContext context) {
    final t = widget.today;
    final m = widget.month;
    final draft = widget.draft;
    final maxOffset = draft != null
        ? 0
        : m
        ? 2
        : DateTime.utc(
                t.year,
                t.month + 3,
                0,
              ).difference(t.subtract(Duration(days: t.weekday - 1))).inDays ~/
              7;
    final minOffset = m
        ? (1900 - t.year) * 12 + 1 - t.month
        : -(t.difference(DateTime.utc(1900)).inDays ~/ 7);
    void move(int n) {
      final next = (offset + n).clamp(minOffset, maxOffset);
      if (next == offset) return;
      Feel.select();
      setState(() {
        direction = n.sign;
        offset = next;
      });
    }

    final rhythm = widget.j.rhythm(t);
    final signals = CalendarSignals(rhythm);
    final estimate = draft == null
        ? FertilityEstimate.forOwner(widget.j, rhythm)
        : null;
    final marks = draft?.days ?? widget.j.days;
    final a = origin, b = endpoint;
    final highlight = <String>{};
    if (a != null && b != null) {
      final low = a.isBefore(b) ? a : b;
      for (var i = 0; i <= a.difference(b).inDays.abs(); i++) {
        highlight.add(iso(low.add(Duration(days: i))));
      }
    }
    final erase = highlight.isNotEmpty && highlight.every(marks.contains);
    final anchor = m
        ? DateTime.utc(t.year, t.month + offset)
        : t.add(Duration(days: 7 * offset));
    final first = anchor.subtract(Duration(days: anchor.weekday - 1));
    final end = m
        ? DateTime.utc(anchor.year, anchor.month + 1, 0)
        : first.add(const Duration(days: 6));
    final c = Theme.of(context).colorScheme;
    final night = c.brightness == Brightness.dark;
    final localEvents = widget.j.dates.values.toSet();
    final visible = <DateTime>[
      for (
        var d = m ? anchor : first;
        !d.isAfter(end);
        d = d.add(const Duration(days: 1))
      )
        d,
    ];
    final paletteByDay = {
      for (final d in visible)
        iso(d): draft == null
            ? signals.shade(d, marked: marks.contains(iso(d)))
            : marks.contains(iso(d))
            ? DayShade.period
            : null,
    };
    final visibleEntries = paletteByDay.keys
        .map((k) => widget.j.entries[k])
        .whereType<Map<String, dynamic>>();
    final hasPms = visibleEntries.any((e) => e['pms'] != null);
    final hasFlow = visibleEntries.any((e) => e['flow'] != null);
    Widget legend(String label, double width, double height, Color color) =>
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: width,
              height: height,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(6),
              ),
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(label, style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
        );
    String shortDate(DateTime d) =>
        '${d.day} ${const ["янв", "фев", "мар", "апр", "мая", "июн", "июл", "авг", "сен", "окт", "ноя", "дек"][d.month - 1]}';
    final label = m
        ? '${const ['Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь', 'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь'][anchor.month - 1]} ${anchor.year}'
        : offset == 0
        ? 'Эта неделя'
        : '${first.month == end.month ? first.day : shortDate(first)}–${shortDate(end)}${end.year == t.year ? "" : " ${end.year}"}';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: widget.practice ? null : (_) => distance = 0,
      onHorizontalDragUpdate: widget.practice
          ? null
          : (d) => distance += d.delta.dx,
      onHorizontalDragEnd: widget.practice
          ? null
          : (details) {
              final speed = details.primaryVelocity ?? 0;
              if (distance.abs() < 36 && speed.abs() < 180) return;
              final right = (distance.abs() >= 36 ? distance : speed) > 0;
              move(right == !m ? 1 : -1);
            },
      child: Column(
        children: [
          if (!widget.practice)
            Row(
              children: [
                IconButton(
                  tooltip: tr('Назад'),
                  onPressed: offset > minOffset ? () => move(-1) : null,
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
                  tooltip: tr('Вперёд'),
                  onPressed: offset < maxOffset ? () => move(1) : null,
                  icon: const Icon(Icons.chevron_right),
                ),
                if (widget.onMonth != null)
                  IconButton(
                    tooltip: tr('Открыть полный календарь'),
                    icon: const Icon(Icons.calendar_month_outlined),
                    onPressed: () => widget.onMonth!(
                      anchor.isAfter(DateTime.utc(t.year, t.month + 3, 0))
                          ? first
                          : anchor,
                    ),
                  ),
                if (widget.onBatch != null)
                  IconButton(
                    tooltip: tr('Выбрать несколько дат'),
                    icon: const Icon(Icons.checklist_rounded),
                    onPressed: () =>
                        widget.onBatch!(anchor.isAfter(t) ? t : anchor),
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
            TweenAnimationBuilder<double>(
              key: ValueKey((offset, week)),
              tween: Tween(
                // The new page slides in from the side it was swiped from.
                begin:
                    widget.j.reduceMotion ||
                        MediaQuery.disableAnimationsOf(context)
                    ? 0.0
                    : direction * 24.0,
                end: 0.0,
              ),
              duration: Motion.medium,
              curve: Curves.easeOutCubic,
              builder: (context, x, child) =>
                  Transform.translate(offset: Offset(x, 0), child: child),
              child: Row(
                children: List.generate(7, (i) {
                  final d = first.add(Duration(days: i + week * 7));
                  if (m && d.month != anchor.month) return const Spacer();
                  final key = iso(d);
                  final active = marks.contains(key), future = d.isAfter(t);
                  final entry = widget.j.entries[key];
                  final fresh =
                      active && draft != null && !draft.original.contains(key);
                  final removed =
                      !active && draft != null && draft.original.contains(key);
                  final selected = highlight.contains(key);
                  final shade = paletteByDay[key];
                  final accent = selected || fresh || draft?.start == d;
                  final bg = accent ? c.tertiary : shade?.fill(night);
                  final ink = accent
                      ? c.onTertiary
                      : shade?.ink(night) ??
                            (future ? c.onSurfaceVariant : c.onSurface);
                  final pms = entry?['pms'] != null;
                  final event = localEvents.contains(key);
                  final flow = entry?['flow'];
                  final signal = pms || event || flow != null;
                  final fertile = estimate?.contains(d) == true && !active;
                  return Expanded(
                    child: GestureDetector(
                      key: cells[week * 7 + i],
                      excludeFromSemantics: true,
                      behavior: HitTestBehavior.opaque,
                      onLongPressStart: future
                          ? null
                          : (_) {
                              Feel.select();
                              setState(() {
                                origin = d;
                                endpoint = d;
                                moved = false;
                              });
                            },
                      onLongPressMoveUpdate: future
                          ? null
                          : (details) =>
                                drag(details.globalPosition, first, anchor),
                      onLongPressEnd: future ? null : (_) => finish(),
                      onLongPressCancel: future
                          ? null
                          : () {
                              if (origin != null) finish(cancel: true);
                            },
                      child: Semantics(
                        container: true,
                        excludeSemantics: true,
                        onTap: future
                            ? widget.onPlan == null
                                  ? null
                                  : () => widget.onPlan!(d)
                            : () => widget.toggle(d),
                        onLongPress: future || widget.onEdit == null
                            ? null
                            : () => widget.onEdit!(d),
                        onLongPressHint: future || widget.onEdit == null
                            ? null
                            : 'Открыть дневник',
                        onTapHint: future
                            ? widget.onPlan == null
                                  ? null
                                  : 'Спланировать поездку'
                            : draft?.range == true
                            ? 'Выбрать границу диапазона'
                            : active
                            ? 'Снять отметку месячных'
                            : 'Отметить день месячных',
                        selected: active || selected || draft?.start == d,
                        label: trn(
                          '${pretty(d)}, ${d.year}${shade == null ? "" : ", ${active ? "" : "оценка: "}${shade.label}"}${fertile ? ", расчётное фертильное окно" : ""}${pms ? ", симптомы ПМС" : ""}${event ? ", важная дата" : ""}${entry != null ? ", есть запись" : ""}${flow == null ? "" : ", ${flowNames[flow]}"}',
                        ),
                        button: !future || widget.onPlan != null,
                        child: InkWell(
                          key: ValueKey('date-$key'),
                          onTap: future
                              ? widget.onPlan == null
                                    ? null
                                    : () => widget.onPlan!(d)
                              : () => widget.toggle(d),
                          child: Container(
                            constraints: const BoxConstraints(minHeight: 48),
                            alignment: Alignment.center,
                            child: Container(
                              alignment: Alignment.center,
                              margin: const EdgeInsets.all(1.5),
                              padding: const EdgeInsets.only(top: 5, bottom: 3),
                              decoration: BoxDecoration(
                                color: bg,
                                borderRadius: BorderRadius.circular(
                                  selected ? 9 : 14,
                                ),
                                border: d == t
                                    ? Border.all(
                                        color: active || accent
                                            ? ink
                                            : c.primary,
                                        width: 2,
                                      )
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
                                        color: ink,
                                        fontWeight: d == t || active
                                            ? FontWeight.bold
                                            : FontWeight.w500,
                                        decoration:
                                            removed ||
                                                selected &&
                                                    erase &&
                                                    highlight.length > 1
                                            ? TextDecoration.lineThrough
                                            : null,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    height: 12,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (fertile)
                                            Icon(
                                              Icons.spa_outlined,
                                              key: ValueKey('fertile-$key'),
                                              size: 12,
                                              color: ink,
                                            ),
                                          if (pms)
                                            Icon(
                                              Icons.diamond,
                                              size: 10,
                                              color: accent || active
                                                  ? ink
                                                  : night
                                                  ? const Color(0xffffb453)
                                                  : const Color(0xff9d4000),
                                            ),
                                          if (event)
                                            Icon(
                                              Icons.star_rounded,
                                              size: 13,
                                              color: active || accent
                                                  ? ink
                                                  : night
                                                  ? const Color(0xffffdb61)
                                                  : const Color(0xff875400),
                                            ),
                                          if (flow != null)
                                            Icon(
                                              flow == 'spot'
                                                  ? Icons.water_drop_outlined
                                                  : Icons.water_drop,
                                              size: 11,
                                              color: ink,
                                            ),
                                          if (!signal && entry != null)
                                            Icon(
                                              Icons.circle,
                                              size: 5,
                                              color: ink,
                                            ),
                                          if (shade == DayShade.forecast)
                                            Icon(
                                              Icons.remove,
                                              size: 12,
                                              color: ink,
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          if (highlight.isNotEmpty)
            Text(
              highlight.length == 1
                  ? 'Проведите по датам'
                  : '${erase ? "Снять" : "Отметить"} · ${highlight.length} дн.',
              style: TextStyle(color: c.primary, fontWeight: FontWeight.bold),
            ),
          if (m ||
              paletteByDay.values.any((s) => s != null) ||
              visibleEntries.isNotEmpty ||
              paletteByDay.keys.any(localEvents.contains))
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 6,
              children: [
                for (final s in DayShade.values)
                  if (paletteByDay.containsValue(s))
                    legend(s.label, 12, 12, s.fill(night)),
                if (draft != null && draft.added.isNotEmpty)
                  legend('Новые', 11, 11, c.tertiary),
                if (visibleEntries.any(
                  (e) => e['flow'] == null && e['pms'] == null,
                ))
                  legend('Дневник', 5, 5, c.primary),
                for (final icon in [
                  if (hasPms)
                    (
                      Icons.diamond,
                      'Симптомы ПМС',
                      night ? const Color(0xffffb453) : const Color(0xff9d4000),
                    ),
                  if (paletteByDay.keys.any(localEvents.contains))
                    (
                      Icons.star_rounded,
                      'Важная дата',
                      night ? const Color(0xffffdb61) : const Color(0xff875400),
                    ),
                  if (hasFlow)
                    (Icons.water_drop_outlined, 'Выделения', c.primary),
                ])
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon.$1, size: 13, color: icon.$3),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          icon.$2,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          if (estimate != null &&
              (visible.any(estimate.contains) ||
                  (!m && offset == 0 && !estimate.end.isBefore(t))))
            FertilityNote(estimate),
          if (offset != 0)
            TextButton(
              onPressed: () => move(-offset),
              child: const Text('К сегодняшней дате'),
            ),
          gap,
        ],
      ),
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
            helpTitle('История', HelpSection.stats, 'Исключение из расчёта'),
            const Text('Снимите отметку, чтобы не учитывать цикл в прогнозах.'),
            for (final p in r.periods.take(6)) row(p),
            if (r.periods.length > 6)
              ExpansionTile(
                key: const ValueKey('older-cycles'),
                tilePadding: EdgeInsets.zero,
                title: Text('Ранние циклы · ${r.periods.length - 6}'),
                children: [for (final p in r.periods.skip(6)) row(p)],
              ),
          ]),
      ],
    );
  }

  Widget row(Period p) => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    title: Text('${pretty(p.start)} ${p.start.year}'),
    subtitle: Text(
      'Менструация: ${p.length} дн. · ${p.interval == 0 ? 'текущий цикл' : 'цикл ${p.interval} дн.'}',
    ),
    value: r.included(p),
    onChanged: (_) => exclude(iso(p.start)),
  );
}
