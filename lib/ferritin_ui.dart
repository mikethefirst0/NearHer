import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';
import 'style.dart';
import 'transitions.dart';

import 'cycle.dart';
import 'ferritin.dart';
import 'journal.dart';
import 'planner_ui.dart' show sendText;
import 'feel.dart';
import 'delight.dart';

String ferritinNumber(double value) {
  final text = value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(1);
  return comma(text);
}

Color _zoneColor(FerritinZone zone) => switch (zone) {
  FerritinZone.veryLow => const Color(0xffc62828),
  FerritinZone.low => const Color(0xffe65100),
  FerritinZone.borderline => const Color(0xffa67c00),
  FerritinZone.comfortable => const Color(0xff2e7d32),
  FerritinZone.high => const Color(0xff6a1b9a),
};

String controlPhrase(int? days) => days == null
    ? 'Дата контроля пока не рассчитана'
    : days > 0
    ? 'Через $days дн.'
    : days == 0
    ? 'Сегодня'
    : 'Просрочен на ${-days} дн.';

double? parseFerritinNumber(String input) =>
    double.tryParse(input.trim().replaceAll(',', '.'));

/// Latest ferritin value; flies between the dashboard tile and the screen.
class FerritinValue extends StatelessWidget {
  const FerritinValue(this.value, {super.key, this.style});
  final double value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Flight(
      tag: 'ferritin-value',
      child: CountUp(
        value,
        (v) => '${ferritinNumber((v * 10).round() / 10)} нг/мл',
        intro: false,
        style: style,
      ),
    ),
  );
}

class FerritinPage extends StatefulWidget {
  const FerritinPage(this.j, this.today, this.change, {super.key});

  final Journal j;
  final DateTime today;
  final ValueChanged<VoidCallback> change;

  @override
  State<FerritinPage> createState() => _FerritinPageState();
}

class _FerritinPageState extends State<FerritinPage> {
  String category = 'all';

  FerritinData get data => widget.j.ferritin;
  Rhythm get rhythm => widget.j.rhythm(widget.today);

  void update(VoidCallback action) {
    setState(() => widget.change(action));
  }

  BleedingSignals bleedingSignals() {
    final cutoff = widget.today.subtract(const Duration(days: 180));
    var longPeriods = 0;
    for (final p in rhythm.periods.take(12)) {
      if (!p.start.isBefore(cutoff) && p.length > 7) longPeriods++;
    }
    var heavyDays = 0;
    for (final e in widget.j.entries.entries) {
      final day = date(e.key);
      if (!day.isBefore(cutoff) &&
          !day.isAfter(widget.today) &&
          e.value['flow'] == 'heavy') {
        heavyDays++;
      }
    }
    return BleedingSignals(
      longPeriods: longPeriods,
      heavyFlowDays: heavyDays,
      clots: data.clots,
      frequentChange: data.frequentChange,
    );
  }

  Future<void> openAddReading() async {
    final reading = await showModalBottomSheet<FerritinReading>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ReadingForm(today: widget.today),
    );
    if (reading == null || !mounted) return;
    final before = data.latestReading?.zone;
    update(() => data.addReading(reading));
    // Celebrate only the transition into the comfortable zone.
    if (before != null &&
        before != FerritinZone.comfortable &&
        data.latestReading?.zone == FerritinZone.comfortable) {
      celebrate(context, color: _zoneColor(FerritinZone.comfortable));
    }
  }

  Future<void> openAddSupplement() async {
    final supplement = await showModalBottomSheet<FerritinSupplement>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _SupplementForm(today: widget.today),
    );
    if (supplement == null || !mounted) return;
    if (!data.addSupplement(supplement)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Не удалось добавить приём: достигнут лимит.'),
        ),
      );
      return;
    }
    update(() {});
  }

  void removeReading(FerritinReading r) {
    update(() => data.readings.remove(r));
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Анализ удалён'),
          action: SnackBarAction(
            label: tr('Вернуть'),
            onPressed: () => update(() => data.addReading(r)),
          ),
        ),
      );
  }

  void removeSupplement(FerritinSupplement s) {
    update(() => data.removeSupplement(s.id));
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Приём железа удалён'),
          action: SnackBarAction(
            label: tr('Вернуть'),
            onPressed: () => update(() => data.addSupplement(s)),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final flags = data.redFlags();
    final signals = bleedingSignals();
    final latest = data.latestReading;
    final zone = latest?.zone;
    return Scaffold(
      appBar: AppBar(title: const Text('Ферритин')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 590),
            child: ListView(
              key: const ValueKey('ferritin-scroll'),
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
              children: [
                _dashboard(context, latest, zone),
                if (flags.isNotEmpty) _redFlags(context, flags),
                _cyclePanel(context, signals),
                _symptomsPanel(context),
                _modesPanel(context, zone),
                _readingsPanel(context),
                _supplementsPanel(context),
                _advicePanel(context, zone),
                _partnerPanel(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dashboard(
    BuildContext context,
    FerritinReading? latest,
    FerritinZone? zone,
  ) {
    final c = Theme.of(context).colorScheme;
    final control = data.controlDate();
    final days = data.daysToControl(widget.today);
    final trend = data.trend;
    return Panel([
      if (latest == null) ...[
        const EmptyMark(Icons.water_drop_outlined),
        gap,
        title('Запасы железа'),
        const Text(
          'Здесь можно вести анализы ферритина, приём железа и самочувствие. Данные хранятся только на этом устройстве.',
        ),
        gap,
      ] else ...[
        title('Последний ферритин'),
        FerritinValue(
          latest.value,
          style: Theme.of(context).textTheme.headlineMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        Text(displayDay(latest.date)),
        gap,
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Container(
              key: const ValueKey('ferritin-zone-badge'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _zoneColor(zone!)),
              ),
              child: Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _zoneColor(zone),
                    ),
                  ),
                  Text(
                    ferritinZoneLabels[zone]!,
                    style: TextStyle(color: c.onSurface),
                  ),
                ],
              ),
            ),
            if (trend != null)
              Text(
                trend > 0
                    ? 'Растёт на ${ferritinNumber(trend)} нг/мл'
                    : trend < 0
                    ? 'Снизился на ${ferritinNumber(-trend)} нг/мл'
                    : 'Без изменений с прошлого анализа',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
        if (data.readings.length >= 2) ...[
          const SizedBox(height: 12),
          _TrendChart(data.ascending),
        ] else ...[
          gap,
          const Text('Добавьте ещё один анализ, чтобы увидеть тренд.'),
        ],
        if (data.crpElevated) ...[
          gap,
          Text(
            'СРБ повышен: ферритин может быть ложно нормальным на фоне воспаления.',
            style: TextStyle(color: c.error, fontWeight: FontWeight.w600),
          ),
        ],
        gap,
      ],
      const Text(
        'Зоны — ориентир, а не диагноз: лаборатории различаются. При воспалении (высокий СРБ) ферритин может быть ложно нормальным.',
      ),
      gap,
      FilledButton.icon(
        key: const ValueKey('ferritin-add-reading'),
        onPressed: openAddReading,
        icon: const Icon(Icons.add),
        label: const Text('Добавить анализ'),
      ),
      const Divider(height: 28),
      Text('Контрольный анализ', style: Theme.of(context).textTheme.labelLarge),
      if (control != null)
        Text(
          '${displayDay(iso(control))} · ${controlPhrase(days)}',
          key: const ValueKey('ferritin-control'),
          style: TextStyle(color: c.primary, fontWeight: FontWeight.w600),
        )
      else
        const Text(
          'Дата контроля появится после добавления приёма железа. Обычно ферритин пересдают через 8–12 недель.',
        ),
      if (data.supplements.isNotEmpty) ...[
        gap,
        const Text('Пересдать через'),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final weeks in const [8, 10, 12])
              ChoiceChip(
                key: ValueKey('ferritin-weeks-$weeks'),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                label: Text('$weeks недель'),
                selected: data.followUpWeeks == weeks,
                onSelected: Feel.tick(
                  (_) => update(() => data.followUpWeeks = weeks),
                ),
              ),
          ],
        ),
      ],
    ], tint: true);
  }

  Widget _redFlags(BuildContext context, List<FerritinFlag> flags) {
    final c = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('ferritin-red-flags'),
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        color: c.errorContainer,
        border: Border.all(color: c.error.withValues(alpha: .55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.warning_amber_rounded, color: c.onErrorContainer),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Обратитесь к врачу',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: c.onErrorContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final f in flags)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '· ${tr(ferritinFlagLabels[f]!)}',
                style: TextStyle(color: c.onErrorContainer),
              ),
            ),
          const SizedBox(height: 6),
          Text(
            'Это не диагноз. Если состояние ухудшается быстро, обратитесь за медицинской помощью.',
            style: TextStyle(color: c.onErrorContainer),
          ),
        ],
      ),
    );
  }

  Widget _cyclePanel(BuildContext context, BleedingSignals signals) {
    final c = Theme.of(context).colorScheme;
    return Panel([
      title('Связь с циклом'),
      const Text(
        'Если менструация длится дольше 7 дней, есть сгустки или средство приходится менять чаще чем раз в 2 часа, это может расходовать запасы железа.',
      ),
      CheckboxListTile(
        key: const ValueKey('ferritin-clots'),
        contentPadding: EdgeInsets.zero,
        title: const Text('Сгустки при менструации'),
        value: data.clots,
        onChanged: (v) => update(() => data.clots = v ?? false),
      ),
      CheckboxListTile(
        key: const ValueKey('ferritin-frequent-change'),
        contentPadding: EdgeInsets.zero,
        title: const Text('Смена средства чаще чем раз в 2 часа'),
        value: data.frequentChange,
        onChanged: (v) => update(() => data.frequentChange = v ?? false),
      ),
      for (final reason in signals.reasons)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('· ${tr(reason)}'),
        ),
      if (signals.risk) ...[
        gap,
        Text(
          'Это повод обсудить с гинекологом, а не норма.',
          style: TextStyle(color: c.primary, fontWeight: FontWeight.w600),
        ),
      ],
    ]);
  }

  Widget _symptomsPanel(BuildContext context) {
    final day = iso(widget.today);
    final check = data.checks[day] ?? const SymptomCheck();
    void save(SymptomCheck next) => update(() => data.setCheck(day, next));
    const scoreLabels = ['Нет', 'Слабо', 'Умеренно', 'Сильно'];
    return Panel([
      title('Самочувствие сегодня'),
      const Text(
        'Отметьте выраженность от 0 до 3. Это помогает врачу увидеть картину целиком.',
      ),
      const SizedBox(height: 8),
      for (final id in ferritinSymptomLabels.keys) ...[
        Text(
          ferritinSymptomLabels[id]!,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (var score = 0; score <= 3; score++)
              ChoiceChip(
                key: ValueKey('symptom-$id-$score'),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                label: Text(scoreLabels[score]),
                selected: (check.scores[id] ?? 0) == score,
                onSelected: Feel.tick((_) {
                  final scores = Map<String, int>.from(check.scores);
                  if (score == 0) {
                    scores.remove(id);
                  } else {
                    scores[id] = score;
                  }
                  save(
                    SymptomCheck(
                      scores: scores,
                      fainting: check.fainting,
                      palpitations: check.palpitations,
                      blackStool: check.blackStool,
                    ),
                  );
                }),
              ),
          ],
        ),
        const SizedBox(height: 10),
      ],
      CheckboxListTile(
        key: const ValueKey('symptom-fainting'),
        contentPadding: EdgeInsets.zero,
        title: const Text('Был обморок'),
        value: check.fainting,
        onChanged: (v) => save(
          SymptomCheck(
            scores: check.scores,
            fainting: v ?? false,
            palpitations: check.palpitations,
            blackStool: check.blackStool,
          ),
        ),
      ),
      CheckboxListTile(
        key: const ValueKey('symptom-palpitations'),
        contentPadding: EdgeInsets.zero,
        title: const Text('Учащённое сердцебиение в покое'),
        value: check.palpitations,
        onChanged: (v) => save(
          SymptomCheck(
            scores: check.scores,
            fainting: check.fainting,
            palpitations: v ?? false,
            blackStool: check.blackStool,
          ),
        ),
      ),
      CheckboxListTile(
        key: const ValueKey('symptom-black-stool'),
        contentPadding: EdgeInsets.zero,
        title: const Text('Чёрный стул'),
        value: check.blackStool,
        onChanged: (v) => save(
          SymptomCheck(
            scores: check.scores,
            fainting: check.fainting,
            palpitations: check.palpitations,
            blackStool: v ?? false,
          ),
        ),
      ),
      if (check.total > 0)
        Text(
          'Сумма симптомов: ${check.total} из 27',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      if (data.checks.length > 1)
        Text(
          'Отметок по дням: ${data.checks.length}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
    ], tint: true);
  }

  Widget _modesPanel(BuildContext context, FerritinZone? zone) {
    final advice = personalizedFerritinAdvice(
      zone,
      data.modes,
      crpElevated: data.crpElevated,
    );
    return Panel([
      title('Ваши особенности'),
      const Text(
        'Выберите то, что относится к вам: подсказки и карточки адаптируются.',
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final e in ferritinModeLabels.entries)
            FilterChip(
              key: ValueKey('ferritin-mode-${e.key}'),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              label: Text(e.value),
              selected: data.modes.contains(e.key),
              onSelected: Feel.tick(
                (v) => update(() {
                  if (v) {
                    data.modes.add(e.key);
                  } else {
                    data.modes.remove(e.key);
                  }
                }),
              ),
            ),
        ],
      ),
      if (advice.isNotEmpty) ...[
        const Divider(height: 26),
        Text(
          'Подсказки для вас',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 4),
        for (final line in advice)
          Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(line)),
      ],
    ]);
  }

  Widget _readingsPanel(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Panel([
      title('Анализы'),
      if (data.readings.isEmpty)
        const Text(
          'Пока нет записанных анализов. Добавьте первый результат бланка.',
        )
      else
        for (final r in data.readings)
          SwipeDelete(
            key: ObjectKey(r),
            onDelete: () => removeReading(r),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    margin: const EdgeInsets.only(top: 6, right: 10),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _zoneColor(r.zone),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${displayDay(r.date)} · ${ferritinNumber(r.value)} нг/мл',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          ferritinZoneLabels[r.zone]!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        if (r.hemoglobin != null)
                          Text(
                            'Гемоглобин: ${ferritinNumber(r.hemoglobin!)} г/л',
                          ),
                        if (r.crp != null)
                          Text('СРБ: ${ferritinNumber(r.crp!)} мг/л'),
                        if (r.lab != null)
                          Plain(
                            r.lab!,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        if (r.note != null) Plain(r.note!),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: tr('Удалить анализ'),
                    icon: Icon(Icons.delete_outline, color: c.onSurfaceVariant),
                    onPressed: () => removeReading(r),
                  ),
                ],
              ),
            ),
          ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const ValueKey('ferritin-add-reading-secondary'),
          onPressed: openAddReading,
          icon: const Icon(Icons.add),
          label: const Text('Добавить анализ'),
        ),
      ),
    ]);
  }

  Widget _supplementsPanel(BuildContext context) {
    return Panel([
      title('Приём железа'),
      if (data.supplements.isEmpty)
        const Text(
          'Добавьте препарат, дозу и схему приёма, чтобы не держать это в голове.',
        )
      else
        for (final s in data.supplements)
          SwipeDelete(
            key: ObjectKey(s),
            onDelete: () => removeSupplement(s),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Plain(
                          s.drug,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Text(
                              '${ferritinNumber(s.doseMg)} мг элементарного железа',
                            ),
                            const Text('·'),
                            Text(ferritinSchedules[s.schedule]!),
                            const Text('·'),
                            Text(s.time),
                            if (s.reminder) ...[
                              const Text('·'),
                              const Text('Напоминание'),
                            ],
                          ],
                        ),
                        Text('Начало приёма: ${displayDay(s.startedOn)}'),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: tr('Удалить приём'),
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => removeSupplement(s),
                  ),
                ],
              ),
            ),
          ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const ValueKey('ferritin-add-supplement'),
          onPressed: openAddSupplement,
          icon: const Icon(Icons.add),
          label: const Text('Добавить приём железа'),
        ),
      ),
    ]);
  }

  Widget _advicePanel(BuildContext context, FerritinZone? zone) {
    final c = Theme.of(context).colorScheme;
    final cards = orderedFerritinCards(zone, data.modes, category: category);
    return Panel([
      title('Советы'),
      Text('Прочитано ${data.readCards.length} из ${ferritinCards.length}'),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          ChoiceChip(
            key: const ValueKey('ferritin-category-all'),
            materialTapTargetSize: MaterialTapTargetSize.padded,
            label: const Text('Все'),
            selected: category == 'all',
            onSelected: Feel.tick((_) => setState(() => category = 'all')),
          ),
          for (final e in ferritinCardCategories.entries)
            ChoiceChip(
              key: ValueKey('ferritin-category-${e.key}'),
              materialTapTargetSize: MaterialTapTargetSize.padded,
              label: Text(e.value),
              selected: category == e.key,
              onSelected: Feel.tick((_) => setState(() => category = e.key)),
            ),
        ],
      ),
      const SizedBox(height: 8),
      for (final card in cards)
        ExpansionTile(
          key: ValueKey('advice-${card.id}'),
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: 12),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          title: Text(
            card.title,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Wrap(
            spacing: 6,
            runSpacing: 2,
            children: [
              Text(
                ferritinCardCategories[card.category]!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              if (ferritinCardRelevant(card, zone, data.modes))
                Text(
                  '· Важно для вас',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: c.primary, fontWeight: FontWeight.w600),
                ),
            ],
          ),
          children: [
            Text(card.text),
            gap,
            const Text(
              'Что сделать сегодня',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            Text(card.action),
            const SizedBox(height: 6),
            Text(
              'Уровень доказательности: ${ferritinEvidenceLabels[card.evidence]!}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                FilterChip(
                  key: ValueKey('advice-read-${card.id}'),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  label: const Text('Прочитано'),
                  selected: data.readCards.contains(card.id),
                  onSelected: Feel.tick(
                    (v) => update(() {
                      if (v) {
                        data.readCards.add(card.id);
                      } else {
                        data.readCards.remove(card.id);
                      }
                    }),
                  ),
                ),
                FilterChip(
                  key: ValueKey('advice-useful-${card.id}'),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  label: const Text('Полезно'),
                  selected: data.usefulCards.contains(card.id),
                  onSelected: Feel.tick(
                    (v) => update(() {
                      if (v) {
                        data.usefulCards.add(card.id);
                      } else {
                        data.usefulCards.remove(card.id);
                      }
                    }),
                  ),
                ),
              ],
            ),
          ],
        ),
    ]);
  }

  Widget _partnerPanel(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final partner = data.partnerInfo(widget.today);
    final zoneLine = partner.zone == null
        ? 'Зона ферритина пока не указана.'
        : 'Зона ферритина: ${ferritinZoneLabels[partner.zone]!}';
    final reminderLine = switch (partner.reminder) {
      'due' => 'Напоминание: пора сдавать контрольный анализ.',
      'soon' => 'Напоминание: скоро контрольный анализ.',
      'planned' => 'Напоминание: контрольный анализ запланирован.',
      _ => 'Напоминание: контрольный анализ пока не запланирован.',
    };
    final shareLines = [zoneLine, reminderLine];
    return Panel([
      title('Для партнёра'),
      SwitchListTile(
        key: const ValueKey('ferritin-partner-share'),
        contentPadding: EdgeInsets.zero,
        title: const Text('Делиться с партнёром'),
        subtitle: const Text('Только зона и напоминание, без цифр'),
        value: data.partnerShare,
        onChanged: (v) => update(() => data.partnerShare = v),
      ),
      if (data.partnerShare) ...[
        Container(
          key: const ValueKey('ferritin-partner-preview'),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: c.surfaceContainerHighest,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in shareLines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(line),
                ),
            ],
          ),
        ),
        gap,
        const Text(
          'Числа анализов, симптомы, заметки и добавки не отправляются.',
        ),
        gap,
        OutlinedButton.icon(
          key: const ValueKey('ferritin-partner-send'),
          onPressed: () => sendText(context, shareLines.map(tr).join('\n')),
          icon: const Icon(Icons.ios_share_outlined),
          label: const Text('Отправить партнёру'),
        ),
      ],
    ]);
  }
}

class _TrendChart extends StatelessWidget {
  const _TrendChart(this.readings);
  final List<FerritinReading> readings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final summary = readings
        .map((r) => '${displayDay(r.date)}: ${ferritinNumber(r.value)}')
        .join(', ');
    return Semantics(
      label: '${tr('График ферритина')}: $summary',
      child: ExcludeSemantics(
        child: SizedBox(
          height: 168,
          width: double.infinity,
          child: CustomPaint(painter: _TrendPainter(readings, scheme)),
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.readings, this.scheme);
  final List<FerritinReading> readings;
  final ColorScheme scheme;
  static const _thresholds = [15.0, 30.0, 50.0, 150.0];
  static const _zones = [
    FerritinZone.veryLow,
    FerritinZone.low,
    FerritinZone.borderline,
    FerritinZone.comfortable,
    FerritinZone.high,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (readings.isEmpty) return;
    final maxValue = readings
        .map((r) => r.value)
        .reduce((a, b) => a > b ? a : b);
    final yMax = maxValue * 1.08 > 200 ? maxValue * 1.08 : 200.0;
    double y(double value) =>
        size.height - (value.clamp(0, yMax) / yMax) * size.height;
    final bounds = [0.0, ..._thresholds, yMax];
    for (var i = 0; i < _zones.length; i++) {
      final top = y(bounds[i + 1]);
      final bottom = y(bounds[i]);
      if (bottom <= top) continue;
      canvas.drawRect(
        Rect.fromLTRB(0, top, size.width, bottom),
        Paint()..color = _zoneColor(_zones[i]).withValues(alpha: .16),
      );
    }
    final grid = Paint()
      ..color = scheme.outlineVariant.withValues(alpha: .6)
      ..strokeWidth = 1;
    for (final t in _thresholds) {
      if (t >= yMax) continue;
      canvas.drawLine(Offset(0, y(t)), Offset(size.width, y(t)), grid);
    }
    const inset = 14.0;
    final points = <Offset>[];
    for (var i = 0; i < readings.length; i++) {
      final x = readings.length == 1
          ? size.width / 2
          : inset + (size.width - 2 * inset) * i / (readings.length - 1);
      points.add(Offset(x, y(readings[i].value)));
    }
    if (points.length > 1) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = scheme.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    for (var i = 0; i < points.length; i++) {
      canvas.drawCircle(
        points[i],
        5.5,
        Paint()..color = _zoneColor(readings[i].zone),
      );
      canvas.drawCircle(points[i], 2.2, Paint()..color = scheme.surface);
    }
  }

  @override
  bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      oldDelegate.readings != readings || oldDelegate.scheme != scheme;
}

class _ReadingForm extends StatefulWidget {
  const _ReadingForm({required this.today});
  final DateTime today;
  @override
  State<_ReadingForm> createState() => _ReadingFormState();
}

class _ReadingFormState extends State<_ReadingForm> {
  late final dateField = TextEditingController(text: iso(widget.today));
  final valueField = TextEditingController();
  final hbField = TextEditingController();
  final crpField = TextEditingController();
  final labField = TextEditingController();
  final noteField = TextEditingController();
  String? error;

  @override
  void dispose() {
    dateField.dispose();
    valueField.dispose();
    hbField.dispose();
    crpField.dispose();
    labField.dispose();
    noteField.dispose();
    super.dispose();
  }

  void save() {
    try {
      final reading = FerritinReading.parse(
        FerritinReading(
          date: dateField.text.trim(),
          value: parseFerritinNumber(valueField.text) ?? double.nan,
          hemoglobin: hbField.text.trim().isEmpty
              ? null
              : parseFerritinNumber(hbField.text) ?? double.nan,
          crp: crpField.text.trim().isEmpty
              ? null
              : parseFerritinNumber(crpField.text) ?? double.nan,
          note: noteField.text.trim().isEmpty ? null : noteField.text,
          lab: labField.text.trim().isEmpty ? null : labField.text,
        ).json(),
      );
      Feel.success();
      Navigator.pop(context, reading);
    } on FormatException {
      setState(() {
        error = 'Проверьте поля: дата в формате ГГГГ-ММ-ДД, ферритин 0–5000, гемоглобин 30–250, СРБ 0–500.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        0,
        18,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title('Новый анализ'),
            TextField(
              key: const ValueKey('reading-date'),
              controller: dateField,
              decoration: InputDecoration(
                labelText: tr('Дата в формате ГГГГ-ММ-ДД'),
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => dateField.text = iso(widget.today),
                child: const Text('Сегодня'),
              ),
            ),
            TextField(
              key: const ValueKey('reading-value'),
              controller: valueField,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(labelText: tr('Ферритин, нг/мл')),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('reading-hemoglobin'),
              controller: hbField,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: tr('Гемоглобин, г/л (необязательно)'),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('reading-crp'),
              controller: crpField,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: tr('СРБ, мг/л (необязательно)'),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('reading-lab'),
              controller: labField,
              maxLength: 80,
              decoration: InputDecoration(
                labelText: tr('Лаборатория (необязательно)'),
              ),
            ),
            TextField(
              key: const ValueKey('reading-note'),
              controller: noteField,
              maxLength: 300,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: tr('Заметка (необязательно)'),
              ),
            ),
            if (error != null) ...[
              Text(error!, style: TextStyle(color: c.error)),
              const SizedBox(height: 8),
            ],
            FilledButton(
              key: const ValueKey('reading-save'),
              onPressed: save,
              child: const Text('Сохранить анализ'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SupplementForm extends StatefulWidget {
  const _SupplementForm({required this.today});
  final DateTime today;
  @override
  State<_SupplementForm> createState() => _SupplementFormState();
}

class _SupplementFormState extends State<_SupplementForm> {
  final drugField = TextEditingController();
  final doseField = TextEditingController();
  late final startField = TextEditingController(text: iso(widget.today));
  final timeField = TextEditingController(text: '08:00');
  String schedule = 'daily';
  bool reminder = true;
  String? error;

  @override
  void dispose() {
    drugField.dispose();
    doseField.dispose();
    startField.dispose();
    timeField.dispose();
    super.dispose();
  }

  void save() {
    try {
      final drug = drugField.text.trim();
      final supplement = FerritinSupplement.parse(
        FerritinSupplement(
          id: '${DateTime.now().microsecondsSinceEpoch}',
          drug: drug,
          doseMg: parseFerritinNumber(doseField.text) ?? double.nan,
          schedule: schedule,
          time: timeField.text.trim(),
          reminder: reminder,
          startedOn: startField.text.trim(),
        ).json(),
      );
      Feel.success();
      Navigator.pop(context, supplement);
    } on FormatException {
      setState(() {
        error = 'Проверьте поля: название препарата, доза 1–400 мг, схема, время ЧЧ:ММ, дата начала ГГГГ-ММ-ДД.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        0,
        18,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            title('Приём железа'),
            TextField(
              key: const ValueKey('supplement-drug'),
              controller: drugField,
              maxLength: 60,
              decoration: InputDecoration(labelText: tr('Препарат')),
            ),
            TextField(
              key: const ValueKey('supplement-dose'),
              controller: doseField,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: tr('Доза элементарного железа, мг'),
              ),
            ),
            const SizedBox(height: 10),
            const Text('Схема приёма'),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final e in ferritinSchedules.entries)
                  ChoiceChip(
                    key: ValueKey('supplement-schedule-${e.key}'),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    label: Text(e.value),
                    selected: schedule == e.key,
                    onSelected: Feel.tick(
                      (_) => setState(() => schedule = e.key),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('supplement-time'),
              controller: timeField,
              keyboardType: TextInputType.datetime,
              decoration: InputDecoration(labelText: tr('Время приёма, ЧЧ:ММ')),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('supplement-start'),
              controller: startField,
              decoration: InputDecoration(
                labelText: tr('Дата начала приёма, ГГГГ-ММ-ДД'),
              ),
            ),
            const SizedBox(height: 4),
            SwitchListTile(
              key: const ValueKey('supplement-reminder'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Напоминание'),
              subtitle: const Text('Показывать время приёма в карточке'),
              value: reminder,
              onChanged: (v) => setState(() => reminder = v),
            ),
            if (error != null) ...[
              Text(error!, style: TextStyle(color: c.error)),
              const SizedBox(height: 8),
            ],
            FilledButton(
              key: const ValueKey('supplement-save'),
              onPressed: save,
              child: const Text('Сохранить приём'),
            ),
          ],
        ),
      ),
    );
  }
}
