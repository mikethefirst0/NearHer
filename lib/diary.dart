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
  'sleepMinutes': 'Сон',
  'tags': 'Мои метки',
};
const choices = {
  'cervical_mucus': ['Сухо', 'Липкие', 'Кремовые', 'Прозрачные'],
  'cervix': ['Низкое', 'Среднее', 'Высокое'],
  'sex': ['С защитой', 'Без защиты', 'Другие ласки'],
};
const sexKeys = ['protected', 'unprotected', 'intimate'];
String decimal(num n) => n.toStringAsFixed(2).replaceAll('.', ',');
String durationLabel(int m) =>
    '${m ~/ 60} ч ${(m % 60).toString().padLeft(2, '0')} мин';
int? parseSleep(String input) {
  final m = RegExp(r'^(\d{1,2})(?::([0-5]\d))?$').firstMatch(input.trim());
  if (m == null) return null;
  final n = int.parse(m[1]!) * 60 + int.parse(m[2] ?? '0');
  return n <= 1440 ? n : null;
}

List<String> recentTags(Journal j) {
  final result = <String, String>{};
  for (final k in j.entries.keys.toList()..sort((a, b) => b.compareTo(a))) {
    for (final tag in List<String>.from(j.entries[k]!['tags'] ?? [])) {
      result.putIfAbsent(tag.toLowerCase(), () => tag);
      if (result.length == 8) return result.values.toList();
    }
  }
  return result.values.toList();
}

String summary(Map<String, dynamic> row) => [
  for (final k in ['pain', 'mood', 'desire'])
    if (row[k] != null) '${labels[k]} ${row[k]}/5',
  if (row['temperature'] != null) '${decimal(row['temperature'])} °C',
  if (row['sleepMinutes'] != null) 'Сон: ${durationLabel(row['sleepMinutes'])}',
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
        suggestions: recentTags(j),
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
    this.suggestions = const [],
  });
  final List<String> suggestions;
  final ValueChanged<Set<String>>? onFields;
  final Set<String> hidden;
  final DateTime day;
  final Map<String, dynamic> original;
  @override
  State<EntryPage> createState() => _EntryState();
}

class _EntryState extends State<EntryPage> {
  List<String> get tags => List<String>.from(row['tags'] ?? []);
  void toggleTag(String tag) {
    final items = tags;
    if (!items.remove(tag)) {
      if (items.length >= 8) return;
      items.add(tag);
    }
    setState(() {
      dirty = true;
      if (items.isEmpty) {
        row.remove('tags');
      } else {
        row['tags'] = items;
      }
    });
  }

  Future<void> inputValue(bool sleep) async {
    final form = GlobalKey<FormState>();
    final minutes = row['sleepMinutes'] as int?;
    final initial = sleep && minutes != null
        ? '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, "0")}'
        : '';
    var raw = initial;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(sleep ? 'Длительность сна' : 'Новая метка'),
        content: Form(
          key: form,
          child: TextFormField(
            key: const ValueKey('privateValue'),
            autofocus: true,
            initialValue: initial,
            autocorrect: false,
            enableSuggestions: false,
            maxLength: sleep ? 5 : 32,
            decoration: InputDecoration(
              hintText: sleep ? '7:30' : 'Например, прогулка',
              helperText: sleep
                  ? 'Часы или часы:минуты'
                  : 'Только в вашем дневнике',
            ),
            onChanged: (v) => raw = v,
            validator: (v) {
              if (sleep) {
                return parseSleep(raw) == null ? 'От 0:00 до 24:00' : null;
              }
              if (raw.trim().isEmpty) return 'Укажите название';
              if (tags.any(
                (e) => e.toLowerCase() == raw.trim().toLowerCase(),
              )) {
                return 'Уже выбрана';
              }
              return null;
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(ctx, raw.trim());
            },
            child: const Text('Готово'),
          ),
        ],
      ),
    );
    if (!mounted || result == null) return;
    if (sleep) {
      setState(() {
        row['sleepMinutes'] = parseSleep(result);
        dirty = true;
      });
    } else {
      toggleTag(
        widget.suggestions.firstWhere(
          (e) => e.toLowerCase() == result.toLowerCase(),
          orElse: () => result,
        ),
      );
    }
  }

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
                if (!hidden.contains('sleepMinutes'))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.bedtime_outlined),
                    title: const Text('Сон'),
                    subtitle: Text(
                      row['sleepMinutes'] == null
                          ? 'Указать длительность'
                          : durationLabel(row['sleepMinutes']),
                    ),
                    onTap: () => inputValue(true),
                    trailing: row['sleepMinutes'] == null
                        ? const Icon(Icons.add)
                        : IconButton(
                            tooltip: 'Убрать сон',
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(() {
                              row.remove('sleepMinutes');
                              dirty = true;
                            }),
                          ),
                  ),
                if (!hidden.contains('tags')) ...[
                  gap,
                  title('Мои метки'),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final tag in {...tags, ...widget.suggestions})
                        FilterChip(
                          label: Text(tag),
                          selected: tags.contains(tag),
                          onSelected: tags.length >= 8 && !tags.contains(tag)
                              ? null
                              : (_) => toggleTag(tag),
                        ),
                      if (tags.length < 8)
                        ActionChip(
                          avatar: const Icon(Icons.add),
                          label: const Text('Своя метка'),
                          onPressed: () => inputValue(false),
                        ),
                    ],
                  ),
                  gap,
                ],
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
