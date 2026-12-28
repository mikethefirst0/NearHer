import 'external.dart';

import 'package:flutter/foundation.dart' show compute, setEquals;

import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'handbook.dart';

import 'journal.dart';
import 'cycle.dart';
import 'files.dart';
import 'style.dart';

class CycleImport {
  final ExternalRows source;
  final List<List<String>> groups = [];
  final original = <String>{};
  final matched = <String>{};
  Map<String, String> availableLevels(Journal journal, Set<String> selection) =>
      {
        for (final day in selection)
          if ((additions.contains(day) || matched.contains(day)) &&
              journal.entries[day]?.containsKey('flow') != true &&
              source.intensities.containsKey(day))
            day: source.intensities[day]!,
      };
  int applySelection(
    Journal journal,
    Set<String> dates,
    Map<String, String> approved,
  ) {
    if (!setEquals(journal.days, original) || !additions.containsAll(dates)) {
      throw StateError('stale selection');
    }
    final levels = availableLevels(journal, {...dates, ...matched});
    journal.days.addAll(dates);
    journal.excluded.addAll(excluded.intersection(dates));
    var count = 0;
    for (final entry in approved.entries) {
      if (levels[entry.key] != entry.value) continue;
      journal.record(entry.key, {
        ...?journal.entries[entry.key],
        'flow': entry.value,
      });
      count++;
    }
    return count;
  }

  Map<String, double> availableTemperatures(Journal journal) => {
    for (final e in source.temperatures.entries)
      if (journal.entries[e.key]?.containsKey('temperature') != true)
        e.key: e.value,
  };
  int applyTemperatures(Journal journal, Map<String, double> approved) {
    final open = availableTemperatures(journal);
    var count = 0;
    for (final e in approved.entries) {
      if (open[e.key] != e.value) continue;
      journal.record(e.key, {
        ...?journal.entries[e.key],
        'temperature': e.value,
      });
      count++;
    }
    return count;
  }

  final Set<String> additions = {}, excluded = {};
  int duplicates = 0, conflicts = 0;
  CycleImport(String raw, Journal j, DateTime today)
    : source = ExternalRows(today) {
    original.addAll(j.days);
    if (raw.length > cycleFileLimit) throw const FormatException();
    final input = raw.trim();
    final rows = <({DateTime start, int n, bool skip})>[];
    void add(Object? d, Object? n, Object? skip) {
      if (d is! String || n is! int || n < 1 || n > 366 || skip is! bool) {
        throw const FormatException();
      }
      final dt = date(d);
      if (dt.year < 1900 || dt.add(Duration(days: n - 1)).isAfter(today)) {
        throw const FormatException();
      }
      rows.add((start: dt, n: n, skip: skip));
    }

    source.read(input, add);
    if ((rows.isEmpty && source.temperatures.isEmpty) || rows.length > 2000) {
      throw const FormatException();
    }
    rows.sort((a, b) => a.start.compareTo(b.start));
    final occupied = {...j.days};
    for (final row in rows) {
      final days = List.generate(
        row.n,
        (i) => iso(row.start.add(Duration(days: i))),
      ).where((k) => source.days.isEmpty || source.days.contains(k)).toList();
      if (days.every(occupied.contains)) {
        if (days.every(original.contains)) matched.addAll(days);
        duplicates++;
        continue;
      }
      if (days.any(occupied.contains) ||
          [-2, -1, row.n, row.n + 1].any(
            (i) => occupied.contains(iso(row.start.add(Duration(days: i)))),
          )) {
        conflicts++;
        continue;
      }
      occupied.addAll(days);
      groups.add(days);
      additions.addAll(days);
      if (row.skip) excluded.add(days.first);
    }
  }
}

CycleImport _parseHistory((String, Set<String>, DateTime) data) =>
    CycleImport(data.$1, Journal()..days.addAll(data.$2), data.$3);

Future<String?> _pickCycles() => pickSummary(cycles: true);

String cycleCsv(Rhythm r) => [
  'startDate;periodLength;excludeFromPrediction',
  for (final p in r.periods) '${iso(p.start)};${p.length};${!r.included(p)}',
].join('\r\n');

class TransferPage extends StatefulWidget {
  const TransferPage(this.j, this.change, {super.key, this.pick = _pickCycles});
  final Future<String?> Function() pick;
  final Journal j;
  final ValueChanged<VoidCallback> change;
  @override
  State<TransferPage> createState() => _TransferState();
}

class _TransferState extends State<TransferPage> {
  CycleImport? plan;
  final omitted = <String>{};
  bool withFlow = false, includeMatched = false, withWarmth = false;
  int shown = 8;
  void reset() {
    plan = null;
    omitted.clear();
    withFlow = false;
    includeMatched = false;
    withWarmth = false;
    shown = 8;
  }

  String? status;
  bool busy = false;
  final today = civil(DateTime.now());
  Future<void> run(bool load) async {
    setState(() {
      busy = true;
      status = null;
      reset();
    });
    try {
      if (load) {
        final text = await widget.pick();
        if (text != null && mounted) {
          final args = (text, {...widget.j.days}, today);
          plan = text.length < 65536
              ? _parseHistory(args)
              : await compute(_parseHistory, args);
        }
      } else {
        await shareTextFile(
          cycleCsv(widget.j.rhythm(today)),
          'nearher-cycles-${iso(today)}.csv',
          mime: 'text/csv',
        );
      }
    } catch (_) {
      status = load
          ? 'Не найдены подходящие даты. Выберите распакованный JSON или CSV до 8 МБ, не более 2 000 периодов. Проверьте формат и даты. Изменений нет.'
          : 'Не удалось подготовить файл.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = plan;
    final selected =
        p?.groups.where((g) => !omitted.contains(g.first)).toList() ??
        <List<String>>[];
    final dates = selected.expand((g) => g).toSet();
    final fresh = p?.availableLevels(widget.j, dates) ?? <String, String>{};
    final prior = p?.availableLevels(widget.j, p.matched) ?? <String, String>{};
    final levels = <String, String>{
      if (withFlow) ...fresh,
      if (includeMatched) ...prior,
    };
    final warm = p?.availableTemperatures(widget.j) ?? <String, double>{};
    final warmth = withWarmth ? warm : <String, double>{};
    final relevant = {...dates, if (p != null) ...p.matched};
    final locked =
        p?.source.intensities.keys
            .where(
              (day) =>
                  relevant.contains(day) &&
                  widget.j.entries[day]?.containsKey('flow') == true,
            )
            .length ??
        0;
    final uncertain = p?.source.ambiguous.intersection(relevant).length ?? 0;
    return Scaffold(
      appBar: AppBar(
        actions: const [HelpButton(HelpSection.backup)],
        title: const Text('История цикла'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              title('Импорт из другого приложения'),
              const Text(
                'Flo, Clue, Drip, NearHer и Peri v1. В Preview используйте тестовые файлы. По умолчанию переносятся только даты месячных.',
              ),
              if (p == null) ...[
                const ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text('Как подготовить файл'),
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Flo · JSON'),
                      subtitle: Text(
                        'Аватар → Помощь → Связаться с нами. Запросите JSON, не TXT. Выберите файл с историей циклов.',
                      ),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Clue · measurements.json'),
                      subtitle: Text(
                        'Меню → Настройки → Скачать мои данные. Распакуйте архив с паролем от Clue на своём устройстве. Выберите measurements.json, не настройки.',
                      ),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('CSV или другой JSON'),
                      subtitle: Text(
                        'Подойдут CSV с датами начала и конца либо длительностью, ежедневные отметки, Drip CSV и JSON, история NearHer / Peri v1. ZIP и PDF не читаются. До 8 МБ.',
                      ),
                    ),
                  ],
                ),
              ],
              gap,
              OutlinedButton.icon(
                onPressed: busy ? null : () => run(true),
                icon: const Icon(Icons.file_open_outlined),
                label: Text(p == null ? 'Выбрать файл' : 'Выбрать другой файл'),
              ),
              if (busy) const LinearProgressIndicator(),
              gap,
              if (status != null) Text(status!),
              if (p != null)
                Panel([
                  title('${p.source.format} · проверка'),
                  Text(
                    'Распознано периодов: ${p.groups.length + p.duplicates + p.conflicts}',
                  ),
                  Text(
                    'Выбрано: ${selected.length} из ${p.groups.length} новых · дней: ${dates.length}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (p.source.startsOnly > 0)
                    Text(
                      'Только начало: ${p.source.startsOnly}. Длительность не указана, отмечен лишь первый день.',
                    ),
                  if (p.source.invalid > 0)
                    Text(
                      'Ошибок: ${p.source.invalid}. Пропущены строки или записи № ${p.source.invalidRows.join(", ")}${p.source.invalid > 5 ? " и другие" : ""}.',
                    ),
                  if (p.source.ignored > 0)
                    Text('Другие или исключённые записи: ${p.source.ignored}'),
                  if (p.source.repeated > 0)
                    Text('Повторных отметок: ${p.source.repeated}'),
                  Text(
                    'Совпадений: ${p.duplicates} · Конфликтов: ${p.conflicts}\nИсключено из расчёта: ${p.excluded.intersection(dates).length}',
                  ),
                  if (dates.isNotEmpty)
                    Text(
                      'С ${displayDay(dates.first)} по ${displayDay(dates.last)}',
                    ),
                  if (p.groups.isNotEmpty)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: const Text('Выбрать периоды'),
                      children: [
                        TextButton(
                          onPressed: () => setState(() {
                            if (omitted.isEmpty) {
                              omitted.addAll(p.groups.map((g) => g.first));
                            } else {
                              omitted.clear();
                            }
                          }),
                          child: Text(
                            omitted.isEmpty ? 'Снять все' : 'Выбрать все',
                          ),
                        ),
                        for (final g in p.groups.reversed.take(shown))
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: !omitted.contains(g.first),
                            title: Text(displayDay(g.first)),
                            subtitle: Text(
                              g.length == 1
                                  ? 'Один день'
                                  : 'По ${displayDay(g.last)} · отметок: ${g.length}',
                            ),
                            onChanged: (v) => setState(() {
                              if (v == true) {
                                omitted.remove(g.first);
                              } else {
                                omitted.add(g.first);
                              }
                            }),
                          ),
                        if (shown < p.groups.length)
                          TextButton(
                            onPressed: () => setState(() => shown += 12),
                            child: const Text('Показать ещё'),
                          ),
                      ],
                    ),
                  if (fresh.isNotEmpty ||
                      warm.isNotEmpty ||
                      prior.isNotEmpty ||
                      locked + uncertain > 0) ...[
                    const Divider(height: 24),
                    title('Дневник'),
                    if (fresh.isNotEmpty)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        key: const ValueKey('import-flow'),
                        title: const Text('Перенести интенсивность'),
                        subtitle: Text(
                          'Новые дни: ${fresh.length}. Только для выбранных периодов.',
                        ),
                        value: withFlow,
                        onChanged: (v) => setState(() => withFlow = v),
                      ),
                    if (prior.isNotEmpty)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        key: const ValueKey('import-existing-flow'),
                        title: const Text('Дополнить прежние даты'),
                        subtitle: Text(
                          'Добавить интенсивность в пустые поля: ${prior.length}. Даты не изменятся.',
                        ),
                        value: includeMatched,
                        onChanged: (v) => setState(() => includeMatched = v),
                      ),
                    if (warm.isNotEmpty)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        key: const ValueKey('import-temperature'),
                        title: const Text('Перенести температуру'),
                        subtitle: Text(
                          'Дней с измерением: ${warm.length}. Только в пустые поля дневника.',
                        ),
                        value: withWarmth,
                        onChanged: (v) => setState(() => withWarmth = v),
                      ),
                    if (locked > 0)
                      Text('Уже заполнено: $locked. Оставим ваши значения.'),
                    if (uncertain > 0)
                      Text(
                        'Разные значения за один день: $uncertain. Пропустим их.',
                      ),
                    if (levels.isNotEmpty)
                      ExpansionTile(
                        tilePadding: EdgeInsets.zero,
                        title: Text('Проверить отметки · ${levels.length}'),
                        children: [
                          for (final e in flowNames.entries)
                            if (levels.containsValue(e.key))
                              ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                title: Text(e.value),
                                trailing: Text(
                                  '${levels.values.where((v) => v == e.key).length}',
                                ),
                              ),
                          for (final day
                              in (levels.keys.toList()..sort()).reversed.take(
                                shown,
                              ))
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(displayDay(day)),
                              subtitle: Text(flowNames[levels[day]]!),
                            ),
                          if (levels.length > shown)
                            TextButton(
                              onPressed: () => setState(() => shown += 12),
                              child: const Text('Ещё отметки'),
                            ),
                        ],
                      ),
                  ],
                  gap,
                  const Text(
                    'Новые периоды с пересечениями пропускаются. Заметки и другие поля дневника не меняются.',
                  ),
                  gap,
                  FilledButton(
                    onPressed: dates.isEmpty && levels.isEmpty && warmth.isEmpty
                        ? null
                        : () {
                            if (!setEquals(widget.j.days, p.original)) {
                              setState(() {
                                reset();
                                status = 'Календарь изменился. Выберите файл ещё раз.';
                              });
                              return;
                            }
                            var filled = 0, measured = 0;
                            widget.change(() {
                              filled = p.applySelection(
                                widget.j,
                                dates,
                                levels,
                              );
                              measured = p.applyTemperatures(widget.j, warmth);
                            });
                            setState(() {
                              reset();
                              status =
                                  'Новых дней: ${dates.length}. Отметок интенсивности: $filled.${measured > 0 ? ' Измерений температуры: $measured.' : ''}';
                            });
                          },
                    child: Text(
                      levels.isEmpty && warmth.isEmpty
                          ? 'Добавить в календарь'
                          : dates.isEmpty
                          ? 'Дополнить дневник'
                          : 'Добавить даты и отметки',
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(reset),
                    child: const Text('Отменить импорт'),
                  ),
                ], tint: true),
              const Divider(height: 32),
              title('Выгрузить даты'),
              const Text(
                'CSV без шифрования. Только начало, длительность и исключение из расчётов. Не содержит дневник, настройки или ключи. Не является полной резервной копией.',
              ),
              gap,
              OutlinedButton.icon(
                onPressed: busy || p != null || widget.j.days.isEmpty
                    ? null
                    : () => run(false),
                icon: const Icon(Icons.ios_share),
                label: const Text('Поделиться CSV'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
