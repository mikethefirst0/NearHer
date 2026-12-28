import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'cycle.dart';
import 'journal.dart';
import 'style.dart';
import 'feel.dart';
import 'handbook.dart';
import 'discoveries.dart';
import 'planning.dart';
import 'diary.dart';
import 'habits.dart';
import 'calendar.dart';
import 'care.dart';
import 'support_data.dart';
import 'support_ui.dart';
import 'sync.dart';
import 'day_signals.dart';
import 'transitions.dart';

Future<void> showPhaseGuide(
  BuildContext context,
  Rhythm rhythm,
  bool discreet, {
  bool openPms = false,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _phaseGuide(rhythm, discreet, openPms: openPms),
);

/// The same guide as a screen, so the cycle ring can fly into it.
Widget _phasePage(Rhythm rhythm, bool discreet) => Scaffold(
  appBar: AppBar(),
  body: SafeArea(
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 590),
        child: _phaseGuide(rhythm, discreet, ring: true),
      ),
    ),
  ),
);

Widget _phaseGuide(
  Rhythm rhythm,
  bool discreet, {
  bool openPms = false,
  bool ring = false,
}) {
  var selected = openPms ? 'pms' : rhythm.phase;
  return StatefulBuilder(
    builder: (ctx, update) {
      final info = ideas[selected] ?? ideas['unknown']!;
      final accent = Theme.of(ctx).colorScheme;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (ring) ...[
              Center(
                child: Flight(tag: ringTag, child: Ring(rhythm, intro: false)),
              ),
              gap,
            ],
            Row(
              children: [
                Expanded(child: title('Фазы цикла')),
                IconButton(
                  tooltip: tr('Закрыть'),
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Text(
              rhythm.paused
                  ? 'Прогноз на паузе. Можно читать справочник без расчёта.'
                  : rhythm.day == null
                  ? 'Для личного расчёта добавьте даты в календарь.'
                  : 'День цикла: ${rhythm.day} · ${phases[rhythm.phase]}',
            ),
            gap,
            Wrap(
              spacing: 6,
              children: [
                for (final key in [
                  ...phases.keys.where((k) => k != 'unknown'),
                  'pms',
                ])
                  ChoiceChip(
                    label: Text(key == 'pms' ? 'ПМС' : phases[key]!),
                    selected: selected == key,
                    onSelected: Feel.tick((_) => update(() => selected = key)),
                  ),
              ],
            ),
            gap,
            if (selected == 'pms')
              const PmsHelp()
            else ...[
              Text(
                info.$1,
                style: Theme.of(ctx).textTheme.titleLarge
                    ?.copyWith(color: accent.primary),
              ),
              gap,
              Text(switch (selected) {
                'menstrual' => 'В дневнике можно отметить интенсивность боли и записать, что помогло. Если удобнее, отметьте сразу несколько дат в календаре.',
                'follicular' => 'Сравните сон и настроение с предыдущими неделями. Для планов важнее самочувствие сегодня, чем номер дня.',
                'ovulation' => 'Это расчётное окно, а не подтверждение овуляции. В дневнике можно сохранить температуру и другие наблюдения.',
                'luteal' => 'Если замечаете повторяющиеся ощущения перед месячными, добавьте свою метку и сравните её по датам в «Анализе».',
                _ => 'Расчётной фазы пока нет. Выберите любую фазу, чтобы прочитать о ней.',
              }),
              const Divider(height: 28),
              helpTitle('Поддержка', HelpSection.care, 'Карточки поддержки'),
              Text(info.$2),
              if (!discreet)
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Близость и комфорт'),
                  children: [Text(info.$3), gap],
                ),
            ],
            gap,
            const Text('Оценка по календарю не подходит для контрацепции.'),
          ],
        ),
      );
    },
  );
}

const ringTag = 'cycle-ring';

class DayHeading extends StatelessWidget {
  const DayHeading(
    this.day, {
    required this.partner,
    required this.discreet,
    super.key,
  });
  final DateTime day;
  final bool partner, discreet;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          Text(
            'Сегодня, ${pretty(day)}',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (!discreet)
            DecoratedBox(
              decoration: BoxDecoration(
                color: c.secondaryContainer,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      partner
                          ? Icons.volunteer_activism_outlined
                          : Icons.spa_outlined,
                      color: c.onSecondaryContainer,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        partner ? 'Поддержка' : 'Мой ритм',
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: c.onSecondaryContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class StatusPrivacy extends StatelessWidget {
  const StatusPrivacy(this.sync, this.openPair, {super.key});
  final PairSync sync;
  final VoidCallback openPair;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: sync,
    builder: (context, _) {
      final checking = sync.loading || sync.editing;
      final allowed = sync.correctRole && sync.fields.contains('dayStatus');
      final active = allowed && !sync.paused;
      final label = checking
          ? 'Проверяем настройки обмена…'
          : allowed
          ? sync.paused
                ? 'Обмен на паузе. После возобновления статус может войти в сводку.'
                : 'Статус включён в автообмен. Изменения могут отправиться без подтверждения.'
          : sync.connected && !sync.correctRole
          ? 'Обмен остановлен: выбрана другая роль.'
          : sync.connected
          ? 'Статус не входит в автоматическую сводку.'
          : 'Статус не отправляется автоматически.';
      return Semantics(
        liveRegion: true,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(
            checking
                ? Icons.hourglass_top
                : active
                ? Icons.sync
                : allowed
                ? Icons.pause_circle_outline
                : Icons.lock_outline,
          ),
          title: Text(label, style: Theme.of(context).textTheme.bodyMedium),
          subtitle: const Text('Разовая сводка настраивается отдельно.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () {
            Feel.select();
            openPair();
          },
        ),
      );
    },
  );
}

class Today extends StatelessWidget {
  const Today(
    this.j,
    this.r,
    this.mark,
    this.change,
    this.open, {
    super.key,
    required this.onBatch,
    required this.onSweep,
    required this.onMonth,
    this.onPlan,
    required this.sync,
  });
  final PairSync sync;
  final ValueChanged<DateTime> onBatch;
  final ValueChanged<PeriodDraft> onSweep;
  final ValueChanged<DateTime> onMonth;
  final ValueChanged<DateTime>? onPlan;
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
    final overdue = next != null && next.isBefore(day);
    final display = next == null
        ? r.paused
              ? 'Прогноз на паузе'
              : r.periods.isNotEmpty && !r.included(r.periods.first)
              ? 'Цикл исключён из расчёта'
              : 'Добавьте даты в календаре'
        : overdue
        ? 'Ориентир прошёл'
        : relativeDay(next, day);
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: title(
                r.day == null
                    ? 'Начните с первой отметки'
                    : (r.paused && r.phase == 'unknown') || overdue
                    ? 'Ваш цикл'
                    : phases[r.phase]!,
              ),
            ),
            const Icon(Icons.info_outline, size: 17),
          ],
        ),
        if (next != null)
          Text(
            'Прогноз месячных · ${pretty(next)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        Text(
          display,
          style: TextStyle(
            fontSize: next != null && !overdue ? 21 : 15,
            fontWeight: FontWeight.w600,
            color: c.onPrimaryContainer,
          ),
        ),
        if (r.typical != null || !r.automatic) ...[
          const SizedBox(height: 6),
          Text(
            r.automatic
                ? 'Обычно ${r.typical} дн.'
                : 'Вручную · ${r.fallback} дн.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Calendar(
          day,
          j,
          mark,
          onMonth: onMonth,
          onPlan: onPlan,
          onSweep: onSweep,
          onBatch: onBatch,
          onEdit: (d) => editDay(context, j, d, change),
        ),
        Panel([
          Semantics(
            button: true,
            label: tr('Справочник фаз'),
            child: PressScale(
              child: OpenCard(
                page: (_) => _phasePage(r, j.discreet),
                builder: (open) => InkWell(
                  key: const ValueKey('phase-guide'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: open,
                  child: LayoutBuilder(
                    builder: (ctx, box) {
                      final stacked =
                          box.maxWidth < 270 ||
                          MediaQuery.textScalerOf(ctx).scale(16) > 21;
                      final ring = SizedBox.square(
                        dimension: stacked ? 104 : box.maxWidth * .39,
                        child: FittedBox(
                          child: Flight(tag: ringTag, child: Ring(r)),
                        ),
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
                ),
              ),
            ),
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
        DiscoveryHint(j, r, () => open(2)),
        if (nearest != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event_available_outlined),
            title: Text(nearest.key),
            subtitle: Text(
              '${relativeDay(date(nearest.value), day)} · ${pretty(date(nearest.value))}',
            ),
            onTap: () => open(j.pairTabVisible ? 3 : 1),
            trailing: const Icon(Icons.chevron_right),
          ),
        Panel([
          helpTitle(
            'Как вы себя чувствуете?',
            HelpSection.home,
            'Как вы себя чувствуете',
          ),
          if (!j.personalOnly) StatusPrivacy(sync, () => open(3)),
          Wrap(
            spacing: 6,
            children: [
              for (final item in moods.entries)
                ChoiceChip(
                  label: Text(item.value),
                  selected: status == item.key,
                  onSelected: Feel.tick(
                    (v) => change(() {
                      if (v) {
                        j.feelings[key] = item.key;
                      } else {
                        j.feelings.remove(key);
                      }
                    }),
                  ),
                ),
            ],
          ),
          if (j.guidance) ...[gap, Text(tip(status, r.phase))],
          if (j.warmNotes &&
              (status == 'low_energy' || status == 'stomach_ache') &&
              !j.hiddenNotes.contains(key)) ...[
            const Divider(height: 24),
            WarmNote(j.notes, day, () {
              change(() => j.hiddenNotes.add(key));
              ScaffoldMessenger.of(context)
                ..removeCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: const Text('Фраза скрыта до завтра'),
                    action: SnackBarAction(
                      label: tr('Вернуть'),
                      onPressed: () => change(() => j.hiddenNotes.remove(key)),
                    ),
                  ),
                );
            }, key: ValueKey(key)),
          ],
          const Divider(height: 20),
          DiaryLink(j, day, change),
          if (changed || count > 0)
            Text(
              '${changed ? 'Запись сохранена' : 'Нет записи'} · Привычки $count/${j.routines.length}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ]),
        if (j.ownerIdeas)
          SupportDeck(
            ideasForDay(
              day,
              partner: false,
              hidden: j.hiddenIdeas,
              phase: r.phase,
              window: r.next != null && !r.next!.isBefore(day),
            ),
            (id, hide) => change(() {
              if (hide) {
                j.hiddenIdeas.add(id);
              } else {
                j.hiddenIdeas.remove(id);
              }
            }),
            key: ValueKey('owner-$key'),
          ),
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
      helpTitle(
        'Насколько меняются даты',
        HelpSection.home,
        'Почему эти даты?',
      ),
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
            'Среднее отклонение: ${comma((checks.fold<int>(0, (v, c) => v + c.error.abs()) / checks.length).toStringAsFixed(1))} дн. · дат: ${checks.length}',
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
            r.automatic
                ? 'Средняя длина для календаря: ${r.average} дн. С большим весом последних записей: ${p.weighted} дн. Разница между самым коротким и длинным из последних циклов: ${p.spread} дн. Это оценка по прошлым данным, а не измеренная точность прогноза.'
                : 'Для календаря вручную выбрано ${r.average} дн. Разброс по прошлым записям: ${p.spread} дн. Он не меняет выбранную длину.',
          ),
        ],
      ),
    ]);
  }
}
