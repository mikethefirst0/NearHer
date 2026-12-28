import 'dart:convert';

import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'handbook.dart';

import 'cycle.dart';
import 'journal.dart';
import 'style.dart';
import 'files.dart';
import 'feel.dart';

class DoctorReport {
  final lengths = <int>[], bleeding = <int>[];
  int get mean => (lengths.reduce((a, b) => a + b) / lengths.length).round();
  int get periodMean =>
      (bleeding.reduce((a, b) => a + b) / bleeding.length).round();
  List<List<String>> get summary => lengths.isEmpty
      ? [
          ['Нет завершённых циклов для расчёта'],
        ]
      : [
          ['Учтено завершённых циклов', '${lengths.length}'],
          ['Средний цикл, дней', '$mean'],
          ['Менструация в среднем, дней', '$periodMean'],
          ['Минимум и максимум, дней', '${lengths.first} … ${lengths.last}'],
          ['Разброс, дней', '${lengths.last - lengths.first}'],
          [
            'Отклонение, дней',
            '${lengths.first - mean} … ${lengths.last - mean}',
          ],
        ];
  final List<List<String>> cycles = [], entries = [];
  final DateTime end;
  final int months;
  late final DateTime start;
  static const headers = [
    'Начало',
    'Цикл, дней',
    'Менструация, дней',
    'В прогнозе',
    'Конец цикла',
    'Последний день менструации',
  ];
  static const daily = [
    'Дата',
    'Боль (1–5)',
    'Настроение (1–5)',
    'Температура °C',
  ];
  DoctorReport(Journal j, this.end, this.months, {bool symptoms = false}) {
    final month = DateTime.utc(end.year, end.month - months, 1);
    final last = DateTime.utc(month.year, month.month + 1, 0).day;
    start = DateTime.utc(month.year, month.month, end.day.clamp(1, last));
    final r = j.rhythm(end);
    for (final p in r.periods) {
      if (p.start.isBefore(start)) continue;
      if (p.interval > 0 && r.included(p)) {
        lengths.add(p.interval);
        bleeding.add(p.length);
      }
      cycles.add([
        iso(p.start),
        p.interval == 0 ? 'Текущий' : '${p.interval}',
        '${p.length}',
        r.included(p) ? 'Да' : 'Нет',
        p.interval == 0 ? '' : iso(p.start.add(Duration(days: p.interval - 1))),
        iso(p.start.add(Duration(days: p.length - 1))),
      ]);
    }
    lengths.sort();
    if (symptoms) {
      for (final k in j.entries.keys.toList()..sort()) {
        if (date(k).isBefore(start) || date(k).isAfter(end)) continue;
        final e = j.entries[k]!;
        if (!['pain', 'mood', 'temperature'].any(e.containsKey)) continue;
        entries.add([
          k,
          for (final field in ['pain', 'mood', 'temperature'])
            e[field] is num ? e[field].toString() : '',
        ]);
      }
    }
  }
  String get range => '${iso(start)} — ${iso(end)}';
  String get csv {
    final rows = [
      headers,
      ...cycles,
      <String>[],
      ['Период отчёта', range],
      ...summary,
      if (entries.isNotEmpty) ...[<String>[], daily, ...entries],
    ].map((row) => row.map(tr).join(';')).join('\r\n');
    return '\uFEFF$rows';
  }

  String get html {
    String table(List<String> head, List<List<String>> rows) =>
        '<table><thead><tr>${head.map((s) => '<th>${tr(s)}</th>').join()}</tr></thead><tbody>${rows.map((row) => '<tr>${row.map((v) => '<td>${const HtmlEscape().convert(tr(v))}</td>').join()}</tr>').join()}</tbody></table>';
    return '<!doctype html><html lang="${english ? 'en' : 'ru'}"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>NearHer</title><style>body{font:16px system-ui;margin:6%;color:#282231}h1{color:#803353}table{font-size:13px;overflow-wrap:anywhere;width:100%;border-collapse:collapse;margin:24px 0}td,th{text-align:left;padding:8px;border-bottom:1px solid #ddd}th{background:#fff1f5}tr{break-inside:avoid}</style><h1>${tr('История цикла')}</h1><p>$range</p><p>${tr('Данные самонаблюдения, не диагноз.')}</p>${table(['Показатель', 'Значение'], summary)}${table(headers, cycles)}${entries.isEmpty ? '' : table(daily, entries)}</html>';
  }
}

class ReportPage extends StatefulWidget {
  const ReportPage(this.j, this.today, {super.key, this.allowShare = true});
  final bool allowShare;
  final Journal j;
  final DateTime today;
  @override
  State<ReportPage> createState() => _ReportState();
}

class _ReportState extends State<ReportPage> {
  int months = 3;
  bool symptoms = false, html = true;
  @override
  Widget build(BuildContext context) {
    final report = DoctorReport(
      widget.j,
      widget.today,
      months,
      symptoms: symptoms,
    );
    return Scaffold(
      appBar: AppBar(
        actions: const [HelpButton(HelpSection.stats)],
        title: const Text('Отчёт для врача'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 590),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              title('За какой период?'),
              Wrap(
                spacing: 8,
                children: [
                  for (final n in [3, 6, 12])
                    ChoiceChip(
                      label: Text('$n мес.'),
                      selected: months == n,
                      onSelected: Feel.tick((_) => setState(() => months = n)),
                    ),
                ],
              ),
              gap,
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Добавить наблюдения'),
                subtitle: const Text('Только боль, настроение и температура'),
                value: symptoms,
                onChanged: (v) => setState(() => symptoms = v),
              ),
              Panel([
                title('Сводка за период'),
                const SizedBox(height: 8),
                for (final row in report.summary)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(child: Text(row.first)),
                        const SizedBox(width: 14),
                        if (row.length > 1)
                          Text(
                            row.last,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                      ],
                    ),
                  ),
                gap,
                const Text(
                  'Текущий и исключённые циклы видны в таблице, но не участвуют в расчётах.',
                ),
              ], tint: true),
              Panel([
                title('Состав файла'),
                Text(
                  '${displayDay(iso(report.start))} – ${displayDay(iso(report.end))}',
                ),
                gap,
                Text(
                  'Циклов: ${report.cycles.length}   ·   Дней с записями: ${report.entries.length}',
                ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Проверить строки'),
                  children: [
                    for (final row in report.cycles)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${displayDay(row.first)} → ${row[4].isEmpty ? "сейчас" : displayDay(row[4])}',
                        ),
                        subtitle: Text(
                          'Цикл: ${row[1]} · Менструация: ${row[2]} дн., до ${displayDay(row[5])} · В прогнозе: ${row[3]}',
                        ),
                      ),
                    for (final row in report.entries)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(displayDay(row.first)),
                        subtitle: Text(
                          [
                            for (int i = 1; i < 4; i++)
                              if (row[i].isNotEmpty)
                                '${DoctorReport.daily[i]}: ${row[i]}',
                          ].join(' · '),
                        ),
                      ),
                  ],
                ),
              ], tint: true),
              title('Формат'),
              Wrap(
                spacing: 8,
                children: [
                  for (final h in [true, false])
                    ChoiceChip(
                      label: Text(h ? 'HTML для печати' : 'CSV для таблиц'),
                      selected: html == h,
                      onSelected: Feel.tick((_) => setState(() => html = h)),
                    ),
                ],
              ),
              gap,
              const Text(
                'Файл без шифрования. Личные заметки и интимные записи не включаются. Проверьте получателя.',
              ),
              gap,
              FilledButton.icon(
                onPressed:
                    !widget.allowShare ||
                        report.cycles.isEmpty && report.entries.isEmpty
                    ? null
                    : () async {
                        try {
                          await shareTextFile(
                            html ? report.html : report.csv,
                            'nearher-${iso(widget.today)}.${html ? 'html' : 'csv'}',
                            mime: html ? 'text/html' : 'text/csv',
                          );
                        } catch (_) {
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Не удалось подготовить файл.'),
                              ),
                            );
                          }
                        }
                      },
                icon: const Icon(Icons.ios_share),
                label: const Text('Поделиться отчётом'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
