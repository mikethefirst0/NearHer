import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'handbook.dart';

import 'cycle.dart';
import 'journal.dart';
import 'style.dart';
import 'feel.dart';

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
  'pms': 'ПМС',
  'flow': 'Кровотечение',
};
const choices = {
  'cervical_mucus': ['Сухо', 'Липкие', 'Кремовые', 'Прозрачные'],
  'cervix': ['Низкое', 'Среднее', 'Высокое'],
  'sex': ['С защитой', 'Без защиты', 'Другие ласки'],
};
const sexKeys = ['protected', 'unprotected', 'intimate'];
String decimal(num n) => comma(n.toStringAsFixed(2));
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

/// Tags shown as chips: current tags first, then suggestions, with spellings
/// that differ only by case merged (the current spelling wins).
List<String> tagChoices(Iterable<String> current, Iterable<String> recent) {
  final seen = <String>{};
  final result = <String>[];
  for (final tag in [...current, ...recent]) {
    final key = tag.trim().toLowerCase();
    if (key.isEmpty || !seen.add(key)) continue;
    result.add(tag);
  }
  return result;
}

String summary(Map<String, dynamic> row) => [
  if (row['pms'] != null) 'ПМС: ${(row['pms'] as List).length}',
  if (row['flow'] != null) flowNames[row['flow']]!,
  for (final k in ['pain', 'mood', 'desire'])
    if (row[k] != null) '${labels[k]} ${row[k]}/5',
  if (row['temperature'] != null) '${decimal(row['temperature'])} °C',
  if (row['sleepMinutes'] != null) 'Сон: ${durationLabel(row['sleepMinutes'])}',
].join('   ·   ');

Future<void> editDay(
  BuildContext context,
  Journal j,
  DateTime day,
  ValueChanged<VoidCallback> change, {
  bool quick = false,
}) async {
  final key = iso(day);
  Set<String>? fields;
  final values = await Navigator.push<Map<String, dynamic>>(
    context,
    MaterialPageRoute(
      builder: (_) => EntryPage(
        day,
        j.entries[key] ?? {},
        hidden: j.disabledFields,
        quick: quick,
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
    this.quick = false,
    this.onFields,
    this.suggestions = const [],
  });
  final List<String> suggestions;
  final ValueChanged<Set<String>>? onFields;
  final Set<String> hidden;
  final bool quick;
  final DateTime day;
  final Map<String, dynamic> original;
  @override
  State<EntryPage> createState() => _EntryState();
}

class _EntryState extends State<EntryPage> {
  List<String> get tags => List<String>.from(row['tags'] ?? []);
  void toggleTag(String tag) {
    final items = tags;
    final lower = tag.toLowerCase();
    final existing = items.indexWhere((e) => e.toLowerCase() == lower);
    if (existing >= 0) {
      items.removeAt(existing);
    } else {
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
              hintText: tr(sleep ? '7:30' : 'Например, прогулка'),
              helperText: trn(
                sleep ? 'Часы или часы:минуты' : 'Только в вашем дневнике',
              ),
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
  late bool quick = widget.quick;
  bool filled(String key) => switch (key) {
    'temperature' => reading != null,
    'note' => note.text.trim().isNotEmpty,
    _ => row[key] is List ? (row[key] as List).isNotEmpty : row[key] != null,
  };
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
              Wrap(
                spacing: 8,
                children: [
                  for (final preset in const {
                    'Основное': ['pain', 'mood', 'desire'],
                    'Самочувствие': [
                      'pain',
                      'mood',
                      'sleepMinutes',
                      'pms',
                      'flow',
                      'note',
                    ],
                    'Все поля': <String>[],
                  }.entries)
                    ActionChip(
                      label: Text(preset.key),
                      onPressed: () => refresh(() {
                        draft.clear();
                        if (preset.value.isNotEmpty) {
                          draft.addAll(
                            labels.keys.where((k) => !preset.value.contains(k)),
                          );
                        }
                      }),
                    ),
                ],
              ),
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
                      onSelected: Feel.tick(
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
        quick = false;
        error = 'Укажите от 35 до 40 °C';
      }
      dirty = true;
    });
  }

  late final row = Map<String, dynamic>.of(widget.original);
  late final note = TextEditingController(text: row['note'] ?? '');
  late final temp = TextEditingController(
    text: comma(row['temperature']?.toString() ?? ''),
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
      setState(() {
        quick = false;
        error = 'Укажите от 35 до 40 °C';
      });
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
    Feel.success();
    Navigator.pop(context, row);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final enabled = labels.keys.where((k) => !hidden.contains(k)).toList();
    final compact = quick && enabled.length > 3;
    final visible = compact ? enabled.take(3) : enabled;
    final count = enabled.where(filled).length;
    final extra = count - visible.where(filled).length;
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
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                pretty(widget.day),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                'Заполнено: $count из ${enabled.length}',
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: c.primary),
              ),
            ],
          ),
          actions: [
            const HelpButton(HelpSection.diary),
            if (widget.onFields != null)
              IconButton(
                tooltip: tr('Поля дневника'),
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
                title(compact ? 'Быстрый ввод' : 'Дневник самочувствия'),
                if (enabled.length > 3)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const ValueKey('diary-mode'),
                      icon: Icon(
                        compact ? Icons.unfold_more : Icons.bolt_outlined,
                      ),
                      label: Text(
                        compact
                            ? 'Все показатели (${enabled.length})'
                            : 'Только первые три',
                      ),
                      onPressed: () => setState(() {
                        if (!compact &&
                            temp.text.trim().isNotEmpty &&
                            reading == null) {
                          error = 'Укажите от 35 до 40 °C';
                          return;
                        }
                        quick = !compact;
                      }),
                    ),
                  ),
                if (extra > 0)
                  Text(
                    'В полной форме также заполнено: $extra',
                    style: TextStyle(color: c.primary),
                  ),
                const Text(
                  'Только для вас. Повторное нажатие снимает отметку.',
                ),
                gap,
                for (final k in ['pain', 'mood', 'desire'])
                  if (visible.contains(k)) ...[
                    gap,
                    Wrap(
                      spacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        title(labels[k]!),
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
                                label: tr('${labels[k]}, $i из 5'),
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
                if (visible.contains('temperature')) ...[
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
                      labelText: tr('Базальная температура'),
                      suffixText: trn('°C'),
                      errorText: trn(error),
                      prefixIcon: const Icon(Icons.thermostat_outlined),
                      suffixIcon: IconButton(
                        tooltip: tr('Очистить температуру'),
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
                if (visible.contains('pms'))
                  ExpansionTile(
                    key: const ValueKey('pms-panel'),
                    tilePadding: EdgeInsets.zero,
                    title: const Text('ПМС'),
                    subtitle: Text(
                      row['pms'] == null
                          ? 'Отметить симптомы'
                          : 'Отмечено: ${(row['pms'] as List).length}',
                    ),
                    children: [
                      const Text(
                        'Это личные наблюдения, а не диагноз. На календаре появится ромб.',
                      ),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final e in pmsSigns.entries)
                            FilterChip(
                              label: Text(e.value),
                              selected:
                                  (row['pms'] as List?)?.contains(e.key) ??
                                  false,
                              onSelected: Feel.tick(
                                (v) => setState(() {
                                  final list = List<String>.from(
                                    row['pms'] ?? [],
                                  );
                                  if (v) {
                                    list.add(e.key);
                                  } else {
                                    list.remove(e.key);
                                  }
                                  if (list.isEmpty) {
                                    row.remove('pms');
                                  } else {
                                    row['pms'] = list;
                                  }
                                  dirty = true;
                                }),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                if (visible.contains('flow'))
                  ExpansionTile(
                    key: const ValueKey('flow-panel'),
                    tilePadding: EdgeInsets.zero,
                    title: const Text('Кровотечение'),
                    subtitle: Text(
                      flowNames[row['flow']] ??
                          'Интенсивность и мажущие выделения',
                    ),
                    children: [
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final e in flowNames.entries)
                            ChoiceChip(
                              label: Text(e.value),
                              selected: row['flow'] == e.key,
                              onSelected: Feel.tick(
                                (_) => choose('flow', e.key),
                              ),
                            ),
                        ],
                      ),
                      const Text(
                        'Эта запись не меняет цикл. Дни месячных отмечайте в календаре отдельно.',
                      ),
                    ],
                  ),
                if (visible.contains('sleepMinutes'))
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
                            tooltip: tr('Убрать сон'),
                            icon: const Icon(Icons.clear),
                            onPressed: () => setState(() {
                              row.remove('sleepMinutes');
                              dirty = true;
                            }),
                          ),
                  ),
                if (visible.contains('tags')) ...[
                  gap,
                  title('Мои метки'),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final tag in tagChoices(tags, widget.suggestions))
                        FilterChip(
                          label: Plain(tag),
                          selected: tags.any(
                            (e) => e.toLowerCase() == tag.toLowerCase(),
                          ),
                          onSelected: Feel.tick(
                            tags.length >= 8 &&
                                    !tags.any(
                                      (e) =>
                                          e.toLowerCase() == tag.toLowerCase(),
                                    )
                                ? null
                                : (_) => toggleTag(tag),
                          ),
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
                if (choices.keys.any(visible.contains))
                  ExpansionTile(
                    key: const ValueKey('intimate-panel'),
                    tilePadding: EdgeInsets.zero,
                    title: const Text('Интимное здоровье'),
                    children: [
                      for (final k in choices.keys)
                        if (visible.contains(k))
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
                                      onSelected: Feel.tick(
                                        (_) => choose(
                                          k,
                                          k == 'sex' ? sexKeys[i] : i + 1,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                    ],
                  ),
                gap,
                if (visible.contains('note'))
                  TextField(
                    controller: note,
                    onChanged: (_) => setState(() => dirty = true),
                    minLines: 2,
                    maxLines: 5,
                    maxLength: 240,
                    decoration: InputDecoration(
                      labelText: tr('Личная заметка'),
                      alignLabelWithHint: true,
                    ),
                  ),
                if (visible.contains('note'))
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
                            final next = '${note.text} ${tr(tag)}'.trim();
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
    final enabled = labels.keys.where((k) => !j.disabledFields.contains(k));
    final text = summary({for (final k in enabled) k: row?[k]});
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.edit_note_rounded),
      title: Text(
        row == null ? 'Записать симптомы' : 'Дневник за ${pretty(day)}',
      ),
      subtitle: Text(
        row == null
            ? enabled.take(3).map((k) => labels[k]!).join(' · ')
            : text.isEmpty
            ? 'Есть личная запись'
            : text,
      ),
      trailing: enabled.length > 3
          ? IconButton(
              tooltip: tr('Быстрый ввод'),
              icon: const Icon(Icons.bolt_outlined),
              onPressed: () => editDay(context, j, day, change, quick: true),
            )
          : const Icon(Icons.chevron_right),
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
