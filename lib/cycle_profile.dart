import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'cycle.dart';
import 'fertility.dart';
import 'journal.dart';
import 'style.dart';

class CycleProfile extends StatelessWidget {
  const CycleProfile(this.j, this.change, {super.key});
  final Journal j;
  final ValueChanged<VoidCallback> change;
  @override
  Widget build(BuildContext context) {
    final r = j.rhythm(civil(DateTime.now()));
    final lengths = r.lengths;
    final automatic = j.autoLengths;
    final reason = j.discreet
        ? 'Даты скрыты, пока включён «Нейтральный заголовок».'
        : FertilityEstimate.reason(r);
    Widget stepper(
      String id,
      String label,
      int n,
      int min,
      int max,
      ValueChanged<int> apply,
    ) {
      return Row(
        children: [
          Expanded(child: Text(label)),
          IconButton.filledTonal(
            key: ValueKey('$id-minus'),
            tooltip: tr('Уменьшить: $label'),
            onPressed: n > min ? () => change(() => apply(n - 1)) : null,
            icon: const Icon(Icons.remove),
          ),
          SizedBox(
            width: 42,
            child: Text(
              '$n',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton.filledTonal(
            key: ValueKey('$id-plus'),
            tooltip: tr('Увеличить: $label'),
            onPressed: n < max ? () => change(() => apply(n + 1)) : null,
            icon: const Icon(Icons.add),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel([
          title(r.regularity),
          if (lengths.length < 3)
            Text(
              'Для оценки нужно ещё завершённых циклов: ${3 - lengths.length}. Исключённые циклы не учитываются.',
            )
          else ...[
            Text(
              '${lengths.first}–${lengths.last} дн.  ·  Циклов: ${lengths.length}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              'Типичный цикл: ${r.typical} дн. Месячные: ${r.typicalPeriod} дн.',
            ),
            const SizedBox(height: 8),
            const Text(
              'Для оценки берём до 12 завершённых циклов. Исключённые записи не учитываем. Это не диагноз.',
            ),
          ],
        ], tint: true),
        SwitchListTile(
          key: const ValueKey('auto-lengths'),
          contentPadding: EdgeInsets.zero,
          title: const Text('Рассчитывать по истории'),
          subtitle: Text(
            automatic
                ? 'Для прогноза используем среднее. После трёх завершённых циклов длительность быстрой отметки определяем по медиане.'
                : 'Календарь использует выбранные длины. История остаётся без изменений.',
          ),
          value: automatic,
          onChanged: (v) => change(() => j.autoLengths = v),
        ),
        if (automatic) ...[
          if (r.average != null && !r.paused)
            Text(
              'Для календаря: цикл ${r.average} дн., месячные ${r.forecastDays} дн.',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          stepper(
            'limit',
            'Циклов для прогноза, включая текущий',
            j.limit,
            2,
            13,
            (n) => j.limit = n,
          ),
          if (r.history.isEmpty)
            const Text(
              'Пока нет завершённых циклов, используем начальные значения.',
            ),
        ],
        if (!automatic || r.history.isEmpty) ...[
          stepper(
            'cycle',
            'Цикл, дней',
            j.fallback,
            21,
            45,
            (n) => j.fallback = n,
          ),
          stepper(
            'period',
            'Месячные, дней',
            j.periodHint,
            2,
            10,
            (n) => j.periodHint = n,
          ),
        ],
        const Divider(height: 30),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          key: const ValueKey('fertile-toggle'),
          value: j.estimateFertileWindow,
          title: const Text('Фертильное окно'),
          subtitle: const Text(
            'Показывать в календаре и на экране «Сегодня». Только для вас.',
          ),
          onChanged: (v) => change(() => j.estimateFertileWindow = v),
        ),
        if (j.estimateFertileWindow) ...[
          if (reason != null)
            Semantics(
              liveRegion: true,
              child: Text(
                reason,
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ),
          const Text(
            'Пять дней до предполагаемой овуляции и сам расчётный день. Календарь не подтверждает овуляцию и не подходит для контрацепции.',
          ),
        ],
        gap,
        DropdownButtonFormField<String>(
          key: const ValueKey('life-stage'),
          initialValue: j.lifeStage,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: tr('Особенности цикла'),
            border: OutlineInputBorder(),
          ),
          items: [
            for (final stage in lifeStages.entries)
              DropdownMenuItem(value: stage.key, child: Text(stage.value)),
          ],
          onChanged: (v) {
            if (v != null) change(() => j.lifeStage = v);
          },
        ),
        const SizedBox(height: 8),
        Text(switch (j.lifeStage) {
          'postpartum' => 'После родов можно вести дневник и отмечать кровотечения отдельно от месячных.',
          'perimenopause' => 'Если интервалы меняются, ориентируйтесь на фактические отметки, а не только на прогноз.',
          'hormonal_contraception' => 'Не используйте календарную оценку овуляции для выбора защиты. Прогноз можно приостановить.',
          'irregular' => 'При разной длине циклов проверяйте диапазон дат в анализе, а не только ближайшую дату.',
          _ => 'Выбор нужен только для личных подсказок.',
        }),
        const SizedBox(height: 6),
        Text(
          'Не передаётся партнёру и не меняет прогноз автоматически.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        gap,
      ],
    );
  }
}
