import 'external.dart';

import 'package:material_ui/material_ui.dart';

import 'journal.dart';
import 'cycle.dart';
import 'files.dart';
import 'style.dart';

class CycleImport {
  final source = ExternalRows();
  final Set<String> additions = {}, excluded = {};
  int duplicates = 0, conflicts = 0;
  CycleImport(String raw, Journal j, DateTime today) {
    if (raw.length > 1048576) throw const FormatException();
    final input = raw.trim();
    final rows = <({DateTime start, int n, bool skip})>[];
    void add(Object? d, Object? n, Object? skip) {
      if (d is! String ||
          n is! int ||
          n < 1 ||
          n > 366 ||
          skip is! bool ||
          rows.length >= 2000) {
        throw const FormatException();
      }
      final dt = date(d);
      if (dt.year < 1900 || dt.add(Duration(days: n - 1)).isAfter(today)) {
        throw const FormatException();
      }
      rows.add((start: dt, n: n, skip: skip));
    }

    source.read(input, add);
    if (rows.isEmpty) throw const FormatException();
    rows.sort((a, b) => a.start.compareTo(b.start));
    final occupied = {...j.days};
    for (final row in rows) {
      final days = List.generate(
        row.n,
        (i) => iso(row.start.add(Duration(days: i))),
      ).where((k) => source.days.isEmpty || source.days.contains(k)).toList();
      if (days.every(occupied.contains)) {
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
      additions.addAll(days);
      if (row.skip) excluded.add(days.first);
    }
  }
}

String cycleCsv(Rhythm r) => [
  'startDate;periodLength;excludeFromPrediction',
  for (final p in r.periods) '${iso(p.start)};${p.length};${!r.included(p)}',
].join('\r\n');

class TransferPage extends StatefulWidget {
  const TransferPage(this.j, this.change, {super.key});
  final Journal j;
  final ValueChanged<VoidCallback> change;
  @override
  State<TransferPage> createState() => _TransferState();
}

class _TransferState extends State<TransferPage> {
  CycleImport? plan;
  String? status;
  bool busy = false;
  final today = civil(DateTime.now());
  Future<void> run(bool load) async {
    setState(() {
      busy = true;
      status = null;
      plan = null;
    });
    try {
      if (load) {
        final text = await pickSummary(history: true);
        if (text != null && mounted) plan = CycleImport(text, widget.j, today);
      } else {
        await shareTextFile(
          cycleCsv(widget.j.rhythm(today)),
          'nearher-cycles-${iso(today)}.csv',
          mime: 'text/csv',
        );
      }
    } catch (_) {
      status = load
          ? 'Не удалось прочитать историю. Проверьте формат, даты и размер до 1 МБ. Изменений нет.'
          : 'Не удалось подготовить файл.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = plan;
    return Scaffold(
      appBar: AppBar(title: const Text('История цикла')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              title('Добавить из файла'),
              const Text(
                'Только тестовые данные. Подойдут JSON NearHer / Peri v1, Drip, CSV NearHer, Clue и Flo. Переносятся только даты менструаций.',
              ),
              gap,
              OutlinedButton.icon(
                onPressed: busy ? null : () => run(true),
                icon: const Icon(Icons.file_open_outlined),
                label: const Text('Выбрать файл'),
              ),
              gap,
              if (status != null) Text(status!),
              if (p != null)
                Panel([
                  title('Новых дней: ${p.additions.length}'),
                  Text('Формат: ${p.source.format}'),
                  if (p.source.startsOnly > 0)
                    Text(
                      'Только начало: ${p.source.startsOnly}. Длительность не указана, отмечен лишь первый день.',
                    ),
                  if (p.source.ignored + p.source.repeated > 0)
                    Text(
                      'Не учтено строк: ${p.source.ignored + p.source.repeated}',
                    ),
                  Text(
                    'Совпало периодов: ${p.duplicates}\nКонфликтов: ${p.conflicts}\nИсключено из расчёта: ${p.excluded.length}',
                  ),
                  if (p.additions.isNotEmpty)
                    Text('С ${p.additions.first} по ${p.additions.last}'),
                  gap,
                  const Text(
                    'Пересечения и соседние периоды пропускаются. Существующие отметки останутся.',
                  ),
                  gap,
                  FilledButton(
                    onPressed: p.additions.isEmpty
                        ? null
                        : () {
                            widget.change(() {
                              widget.j.days.addAll(p.additions);
                              widget.j.excluded.addAll(p.excluded);
                            });
                            setState(() {
                              plan = null;
                              status =
                                  'Добавлено дней: ${p.additions.length}. Проверьте календарь.';
                            });
                          },
                    child: const Text('Добавить в календарь'),
                  ),
                ], tint: true),
              const Divider(height: 32),
              title('Выгрузить даты'),
              const Text(
                'CSV без шифрования. Только начало, длительность и исключение из расчётов. Не содержит дневник, настройки или ключи. Не является полной резервной копией.',
              ),
              gap,
              OutlinedButton.icon(
                onPressed: busy || widget.j.days.isEmpty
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
