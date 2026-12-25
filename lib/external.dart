import 'dart:convert';

import 'cycle.dart';

DateTime externalDay(Object? raw) {
  if (raw is! String) throw const FormatException();
  final s = raw.trim();
  final match = RegExp(r'^(\d\d)\.(\d\d)\.(\d{4})$').firstMatch(s);
  if (match != null) return date('${match[3]}-${match[2]}-${match[1]}');
  if (s.length > 10 && s[10] == 'T' && DateTime.tryParse(s) != null) {
    return date(s.substring(0, 10));
  }
  return date(s);
}

List<String> _fields(String line, String sep) {
  final parts = <String>[];
  var quoted = false;
  final b = StringBuffer();
  for (int i = 0; i < line.length; i++) {
    final ch = line[i];
    if (ch == '"') {
      if (quoted && i + 1 < line.length && line[i + 1] == '"') {
        b.write('"');
        i++;
      } else {
        quoted = !quoted;
      }
    } else if (ch == sep && !quoted) {
      parts.add(b.toString().trim());
      b.clear();
    } else {
      b.write(ch);
    }
  }
  if (quoted) throw const FormatException();
  parts.add(b.toString().trim());
  return parts;
}

class ExternalRows {
  String format = '';
  int startsOnly = 0, ignored = 0, repeated = 0;
  final days = <String>{};
  bool _period(Object? value) => const {
    'light',
    'medium',
    'heavy',
    'very heavy',
    '1',
    '2',
    '3',
    'true',
  }.contains(value.toString().trim().toLowerCase());
  void _mark(Object? value) {
    if (!days.add(iso(externalDay(value)))) repeated++;
  }

  void read(String text, void Function(Object?, Object?, Object?) add) {
    if (text.contains('\u0000')) throw const FormatException();
    if (text.startsWith('{') || text.startsWith('[')) {
      final root = jsonDecode(text);
      if (root is Map && root.containsKey('cycles')) {
        if (root['version'] != 1 || root['cycles'] is! List) {
          throw const FormatException();
        }
        format = 'NearHer / Peri';
        for (final item in root['cycles']) {
          if (item is! Map ||
              item['cycleLength'] is! int ||
              item['cycleLength'] < 0) {
            throw const FormatException();
          }
          add(
            item['startDate'],
            item['periodLength'],
            item['excludeFromPrediction'] ?? false,
          );
        }
        return;
      }
      final records = root is Map ? root['cycleDays'] ?? root['data'] : root;
      if (records is! List || records.length > 50000) {
        throw const FormatException();
      }
      format = 'Drip JSON';
      for (final item in records) {
        if (item is! Map) throw const FormatException();
        final b = item['bleeding'];
        if (item['exclude'] == true || (b is Map && b['exclude'] == true)) {
          ignored++;
          continue;
        }
        if (item['period'] == true || _period(b is Map ? b['value'] : b)) {
          _mark(item['date']);
        } else {
          ignored++;
        }
      }
    } else {
      final lines = const LineSplitter().convert(text);
      if (lines.isEmpty || lines.length > 50001) throw const FormatException();
      final sep = lines.first.contains(';') ? ';' : ',';
      final names = _fields(
        lines.first,
        sep,
      ).map((v) => v.toLowerCase().replaceAll(RegExp('[ _-]'), '')).toList();
      if (names.toSet().length != names.length) throw const FormatException();
      final daily = names.toSet().containsAll(['date', 'category', 'value']);
      final event = names.toSet().containsAll(['date', 'event']);
      final start = names.indexWhere(
        (v) =>
            const {'periodstartdate', 'periodstart', 'startdate'}.contains(v),
      );
      if (!daily && !event && start < 0) throw const FormatException();
      format = daily
          ? 'Clue CSV'
          : names.contains('excludefromprediction')
          ? 'NearHer CSV'
          : 'Flo / CSV';
      for (final line in lines.skip(1)) {
        if (line.trim().isEmpty) continue;
        final cells = _fields(line, sep);
        if (cells.length != names.length) throw const FormatException();
        final record = Map.fromIterables(names, cells);
        if (daily) {
          if ([
                'period',
                'bleeding',
              ].contains(record['category']!.toLowerCase()) &&
              _period(record['value'])) {
            _mark(record['date']);
          } else {
            ignored++;
          }
          continue;
        }
        if (event &&
            record['event']!.toLowerCase().replaceAll(' ', '_') !=
                'period_start') {
          ignored++;
          continue;
        }
        final day = externalDay(event ? record['date'] : cells[start]);
        final end =
            record['periodenddate'] ?? record['enddate'] ?? record['periodend'];
        final length = record['periodlength'];
        int n;
        if (length != null) {
          n = int.parse(length);
        } else if (end != null) {
          n = externalDay(end).difference(day).inDays + 1;
        } else {
          n = 1;
          startsOnly++;
        }
        if (n < 1 || n > (format == 'NearHer CSV' ? 366 : 30)) {
          throw const FormatException();
        }
        add(
          iso(day),
          n,
          bool.parse(
            record['excludefromprediction'] ?? 'false',
            caseSensitive: false,
          ),
        );
      }
    }
    final ordered = days.toList()..sort();
    for (int i = 0; i < ordered.length;) {
      final first = date(ordered[i++]);
      var last = first;
      while (i < ordered.length &&
          date(ordered[i]).difference(last).inDays <= 2) {
        last = date(ordered[i++]);
      }
      final n = last.difference(first).inDays + 1;
      if (n > 30) throw const FormatException();
      add(iso(first), n, false);
    }
  }
}
