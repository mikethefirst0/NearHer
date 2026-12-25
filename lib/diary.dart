import 'package:material_ui/material_ui.dart';

import 'cycle.dart';
import 'journal.dart';
import 'style.dart';

const labels = {
  'pain': 'Боль',
  'mood': 'Настроение',
  'desire': 'Желание',
  'temperature': 'Температура',
  'cervical_mucus': 'Выделения',
  'cervix': 'Положение шейки матки',
  'sex': 'Близость',
  'note': 'Заметка',
};
const choices = {
  'cervical_mucus': ['Сухо', 'Липкие', 'Кремовые', 'Прозрачные'],
  'cervix': ['Низкое', 'Среднее', 'Высокое'],
  'sex': ['С защитой', 'Без защиты', 'Другие ласки'],
};
const sexKeys = ['protected', 'unprotected', 'intimate'];
String decimal(num n) => n.toStringAsFixed(2).replaceAll('.', ',');
String summary(Map<String, dynamic> row) => [
  for (final k in ['pain', 'mood', 'desire'])
    if (row[k] != null) '${labels[k]} ${row[k]}/5',
  if (row['temperature'] != null) '${decimal(row['temperature'])} °C',
].join('   ·   ');

Future<void> editDay(
  BuildContext context,
  Journal j,
  DateTime day,
  ValueChanged<VoidCallback> change,
) async {
  final key = iso(day);
  Set<String>? fields;
  final values = await Navigator.push<Map<String, dynamic>>(
    context,
    MaterialPageRoute(
      builder: (_) => EntryPage(
        day,
        j.entries[key] ?? {},
        hidden: j.disabledFields,
        onFields: (value) => fields = value,
      ),
    ),
  );
  if (values != null && context.mounted) {
    change(() {
      if (fields != null) {
        j.disabledFields
          ..clear()
          ..addAll(fields!);
      }
      j.record(key, values);
    });
  }
}

class EntryPage extends StatefulWidget {
  const EntryPage(
    this.day,
    this.original, {
    super.key,
    this.hidden = const {},
    this.onFields,
  });
  final ValueChanged<Set<String>>? onFields;
  final Set<String> hidden;
  final DateTime day;
  final Map<String, dynamic> original;
  @override
  State<EntryPage> createState() => _EntryState();
}

class _EntryState extends State<EntryPage> {
  late final hidden = Set<String>.of(widget.hidden);
  double? get reading {
    final value = double.tryParse(temp.text.trim().replaceAll(',', '.'));
    return value != null && value.isFinite && value >= 35 && value <= 40
        ? value
        : null;
  }

  void adjust(int step) {
    final value = reading;
    if (value == null) return;
    final next = ((value * 100).round() + step).clamp(3500, 4000);
    setState(() {
      temp.text = decimal(next / 100);
      dirty = true;
      error = null;
    });
  }

  Future<void> customize() async {
    final draft = Set<String>.of(hidden);
    final chosen = await showModalBottomSheet<Set<String>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(
        builder: (_, refresh) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              title('Поля дневника'),
              const Text(
                'Скрытые данные останутся в истории. Настройки применятся при сохранении записи.',
              ),
              gap,
              Wrap(
                spacing: 8,
                children: [
                  for (final e in labels.entries)
                    FilterChip(
                      key: ValueKey('field-${e.key}'),
                      label: Text(e.value),
                      selected: !draft.contains(e.key),
                      onSelected:
                          !draft.contains(e.key) &&
                              draft.length == labels.length - 1
                          ? null
                          : (enabled) => refresh(() {
                              if (enabled) {
                                draft.remove(e.key);
                              } else {
                                draft.add(e.key);
                              }
                            }),
                    ),
                ],
              ),
              gap,
              FilledButton(
                onPressed: () => Navigator.pop(sheet, draft),
                child: const Text('Применить'),
              ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || chosen == null) return;
    setState(() {
      hidden
        ..clear()
        ..addAll(chosen);
      if (temp.text.trim().isNotEmpty && reading == null) {
        hidden.remove('temperature');
        error = 'Укажите от 35 до 40 °C';
      }
      dirty = true;
    });
  }

  late final row = Map<String, dynamic>.of(widget.original);
  late final note = TextEditingController(text: row['note'] ?? '');
  late final temp = TextEditingController(
    text: row['temperature']?.toString().replaceAll('.', ',') ?? '',
  );
  String? error;
  bool dirty = false;
  @override
  void dispose() {
    note.dispose();
    temp.dispose();
    super.dispose();
  }

  void choose(String k, Object value) => setState(() {
    dirty = true;
    if (row[k] == value) {
      row.remove(k);
    } else {
      row[k] = value;
    }
  });
  void save() {
    final raw = temp.text.trim().replaceAll(',', '.');
    final t = double.tryParse(raw);
    if (raw.isNotEmpty && (t == null || !t.isFinite || t < 35 || t > 40)) {
      setState(() => error = 'Укажите от 35 до 40 °C');
      return;
    }
    if (t != null) {
      row['temperature'] = t;
    } else {
      row.remove('temperature');
    }
    if (note.text.trim().isEmpty) {
      row.remove('note');
    } else {
      row['note'] = note.text.trim();
    }
    widget.onFields?.call(Set.of(hidden));
    Navigator.pop(context, row);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return PopScope(
      canPop: !dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !dirty) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Оставить без сохранения?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Продолжить'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Выйти'),
              ),
            ],
          ),
        );
        if (ok == true && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(pretty(widget.day)),
          actions: [
            if (widget.onFields != null)
              IconButton(
                tooltip: 'Поля дневника',
                onPressed: customize,
                icon: const Icon(Icons.tune_rounded),
              ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: save,
            child: const Text('Сохранить запись'),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
              children: [
                title('Дневник самочувствия'),
                const Text(
                  'Только для вас. Повторное нажатие снимает отметку.',
                ),
                gap,
                for (final k in ['pain', 'mood', 'desire'])
                  if (!hidden.contains(k)) ...[
                    gap,
                    Row(
                      children: [
                        Expanded(child: title(labels[k]!)),
                        Text(
                          row[k] == null ? 'Не указано' : '${row[k]} из 5',
                          style: TextStyle(color: c.primary),
                        ),
                      ],
                    ),
                    LayoutBuilder(
                      builder: (_, box) => Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          for (int i = 1; i <= 5; i++)
                            SizedBox(
                              width: ((box.maxWidth - 20) / 5).clamp(44, 108),
                              child: Semantics(
                                selected: row[k] == i,
                                label: '${labels[k]}, $i из 5',
                                child: FilledButton.tonal(
                                  key: ValueKey('$k$i'),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: row[k] == i
                                        ? c.primary
                                        : i < (row[k] ?? 0)
                                        ? c.primaryContainer
                                        : c.surfaceContainerHigh,
                                    foregroundColor: row[k] == i
                                        ? c.onPrimary
                                        : i < (row[k] ?? 0)
                                        ? c.onPrimaryContainer
                                        : c.onSurface,
                                    padding: EdgeInsets.zero,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(15),
                                    ),
                                  ),
                                  onPressed: () => choose(k, i),
                                  child: Text('$i'),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            k == 'pain'
                                ? 'Нет'
                                : k == 'mood'
                                ? 'Тяжёлое'
                                : 'Низкое',
                          ),
                        ),
                        Expanded(
                          child: Text(
                            k == 'pain'
                                ? 'Сильная'
                                : k == 'mood'
                                ? 'Отличное'
                                : 'Высокое',
                            textAlign: TextAlign.end,
                          ),
                        ),
                      ],
                    ),
                    gap,
                  ],
                gap,
                if (!hidden.contains('temperature')) ...[
                  TextField(
                    key: const ValueKey('temperature'),
                    controller: temp,
                    onChanged: (_) => setState(() {
                      dirty = true;
                      error = null;
                    }),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Базальная температура',
                      suffixText: '°C',
                      errorText: error,
                      prefixIcon: const Icon(Icons.thermostat_outlined),
                      suffixIcon: IconButton(
                        tooltip: 'Очистить температуру',
                        onPressed: () => setState(() {
                          temp.clear();
                          dirty = true;
                          error = null;
                        }),
                        icon: const Icon(Icons.clear),
                      ),
                    ),
                  ),
                  if (temp.text.isNotEmpty && reading != null)
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      children: [
                        for (final step in [-10, -1, 1, 10])
                          OutlinedButton(
                            key: ValueKey('temp$step'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                            onPressed:
                                (reading == 35 && step < 0) ||
                                    (reading == 40 && step > 0)
                                ? null
                                : () => adjust(step),
                            child: Text(
                              '${step > 0 ? "+" : "−"}${decimal(step.abs() / 100)}',
                            ),
                          ),
                      ],
                    ),
                ],
                gap,
                if (choices.keys.any((k) => !hidden.contains(k)))
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text('Интимное здоровье'),
                    children: [
                      for (final k in choices.keys)
                        if (!hidden.contains(k))
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              gap,
                              title(labels[k]!),
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (final (i, v) in choices[k]!.indexed)
                                    ChoiceChip(
                                      label: Text(v),
                                      selected:
                                          row[k] ==
                                          (k == 'sex' ? sexKeys[i] : i + 1),
                                      onSelected: (_) => choose(
                                        k,
                                        k == 'sex' ? sexKeys[i] : i + 1,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                    ],
                  ),
                gap,
                if (!hidden.contains('note'))
                  TextField(
                    controller: note,
                    onChanged: (_) => setState(() => dirty = true),
                    minLines: 2,
                    maxLines: 5,
                    maxLength: 240,
                    decoration: const InputDecoration(
                      labelText: 'Личная заметка',
                      alignLabelWithHint: true,
                    ),
                  ),
                if (!hidden.contains('note'))
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final tag in [
                        'Сон',
                        'Стресс',
                        'Тренировка',
                        'Поездка',
                      ])
                        ActionChip(
                          label: Text(tag),
                          onPressed: () {
                            final next = '${note.text} $tag'.trim();
                            if (next.length <= 240) {
                              note.text = next;
                              setState(() => dirty = true);
                            }
                          },
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DiaryLink extends StatelessWidget {
  const DiaryLink(this.j, this.day, this.change, {super.key});
  final Journal j;
  final DateTime day;
  final ValueChanged<VoidCallback> change;
  @override
  Widget build(BuildContext context) {
    final row = j.entries[iso(day)];
    final text = summary(row ?? {});
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.edit_note_rounded),
      title: Text(
        row == null ? 'Записать симптомы' : 'Дневник за ${pretty(day)}',
      ),
      subtitle: Text(
        row == null
            ? 'Боль, настроение, температура'
            : text.isEmpty
            ? 'Есть личная запись'
            : text,
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => editDay(context, j, day, change),
    );
  }
}

class DiaryHistory extends StatelessWidget {
  const DiaryHistory(this.j, this.today, this.change, {super.key});
  final Journal j;
  final DateTime today;
  final ValueChanged<VoidCallback> change;
  @override
  Widget build(BuildContext context) {
    final keys = j.entries.keys.toList()..sort((a, b) => b.compareTo(a));
    return Panel([
      title('Дневник'),
      OutlinedButton.icon(
        icon: const Icon(Icons.event_outlined),
        label: const Text('Запись за другую дату'),
        onPressed: () async {
          final d = await showDatePicker(
            context: context,
            firstDate: DateTime(1900),
            lastDate: today,
            initialDate: today,
          );
          if (d != null && context.mounted) {
            await editDay(context, j, civil(d), change);
          }
        },
      ),
      for (final k in keys.take(5)) DiaryLink(j, date(k), change),
      if (keys.length > 5)
        ExpansionTile(
          title: const Text('Ранние записи'),
          children: [
            for (final k in keys.skip(5)) DiaryLink(j, date(k), change),
          ],
        ),
    ]);
  }
}
