import 'dart:convert';

import 'cycle.dart';

DateTime externalDay(Object? raw) {
  if (raw is! String) throw const FormatException();
  final s = raw.trim();
  final match = RegExp(r'^(\d\d)\.(\d\d)\.(\d{4})$').firstMatch(s);
  if (match != null) return date('${match[3]}-${match[2]}-${match[1]}');
  if (s.length > 10 &&
      (s[10] == 'T' || s[10] == ' ') &&
      DateTime.tryParse(s) != null) {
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
  ExternalRows(this.today);
  final DateTime today;
  String format = '';
  int startsOnly = 0, ignored = 0, repeated = 0, invalid = 0;
  final invalidRows = <int>[];
  void _attempt(int index, void Function() task) {
    try {
      task();
    } on FormatException {
      invalid++;
      if (invalidRows.length < 5) invalidRows.add(index);
    }
  }

  final days = <String>{};
  final intensities = <String, String>{};
  final temperatures = <String, double>{};
  final ambiguous = <String>{};
  void _intensity(String key, Object? raw, {bool flo = false}) {
    if (ambiguous.contains(key) || raw == null) return;
    final name = raw.toString().trim().toLowerCase();
    final level = switch (name) {
      'light' || 'легкие' || 'лёгкие' || 'слабые' => 'light',
      'medium' || 'средние' || 'умеренные' => 'medium',
      'heavy' || 'обильные' => 'heavy',
      'spotting' when flo => 'spot',
      '0' when flo => 'spot',
      '1' when flo => 'light',
      '2' when flo => 'medium',
      '3' when flo => 'heavy',
      _ => null,
    };
    if (level == null) return;
    if (intensities.containsKey(key) && intensities[key] != level) {
      intensities.remove(key);
      ambiguous.add(key);
    } else {
      intensities[key] = level;
    }
  }

  void _floLevels(Object? value, DateTime first, int length) {
    if (value is String) {
      try {
        value = jsonDecode(value);
      } on FormatException {
        return;
      }
    }
    if (value is! Map) return;
    for (int i = 0; i < length; i++) {
      _intensity(iso(first.add(Duration(days: i))), value['$i'], flo: true);
    }
  }

  bool _period(Object? value) => const {
    'light',
    'medium',
    'heavy',
    'very heavy',
    'very_heavy',
    'super_heavy',
    'super heavy',
    'veryheavy',
    'period',
    'yes',
    '4',
    'да',
    'легкие',
    'лёгкие',
    'средние',
    'обильные',
    'слабые',
    'умеренные',
    'менструация',
    '1',
    '2',
    '3',
    'true',
  }.contains(value.toString().trim().toLowerCase());
  void _mark(Object? value, [Object? level]) {
    final day = externalDay(value);
    if (day.year < 1900 || day.isAfter(today)) throw const FormatException();
    if (!days.add(iso(day))) repeated++;
    _intensity(iso(day), level);
  }

  int _span(
    Object? start,
    Object? end,
    Object? count,
    void Function(Object?, Object?, Object?) add, {
    bool skip = false,
    bool own = false,
  }) {
    final d = externalDay(start);
    final until = end == null || end == ''
        ? null
        : externalDay(end).difference(d).inDays + 1;
    final length = count == null || count == ''
        ? null
        : int.parse(count.toString(), radix: 10);
    if (length != null && until != null && until != length) {
      throw const FormatException();
    }
    final n = length ?? until ?? 1;
    if (n < 1 || n > (own ? 366 : 30)) throw const FormatException();
    add(iso(d), n, skip);
    if (until == null && length == null) startsOnly++;
    return n;
  }

  void read(String text, void Function(Object?, Object?, Object?) add) {
    if (text.contains('\u0000')) throw const FormatException();
    if (text.startsWith('{') || text.startsWith('[')) {
      final root = jsonDecode(text);
      final data = root is Map ? root['operationalData'] : null;
      final flo = data is Map
          ? data['cycles']
          : root is Map
          ? root['cycles']
          : null;
      if (flo is List &&
          (data is Map ||
              (root is Map &&
                  !root.containsKey('version') &&
                  flo.any(
                    (v) => v is Map && v.containsKey('period_start_date'),
                  )))) {
        if (flo.length > 2000) throw const FormatException();
        format = 'Flo JSON';
        for (final (i, row) in flo.indexed) {
          _attempt(i + 1, () {
            if (row is! Map) throw const FormatException();
            if (row['predicted'] == true ||
                row['is_prediction'] == true ||
                row['deleted'] == true) {
              ignored++;
              return;
            }
            final length = _span(
              row['period_start_date'],
              row['period_end_date'],
              row['period_length'],
              add,
            );
            _floLevels(
              row['period_intensity'],
              externalDay(row['period_start_date']),
              length,
            );
          });
        }
        return;
      }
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
      final records = root is Map
          ? root['measurements'] ?? root['cycleDays'] ?? root['data']
          : root;
      if (records is! List || records.length > 50000) {
        throw const FormatException();
      }
      final clue = records.any(
        (v) => v is Map && v['type'] == 'period' && v.containsKey('value'),
      );
      format = clue ? 'Clue JSON' : 'Drip JSON';
      for (final (i, item) in records.indexed) {
        _attempt(i + 1, () {
          if (item is! Map) throw const FormatException();
          final b = item['bleeding'];
          if (item['exclude'] == true ||
              item['deleted'] == true ||
              item['predicted'] == true ||
              (b is Map && b['exclude'] == true)) {
            ignored++;
            return;
          }
          if (clue) {
            final value = item['value'];
            if (item['type'] == 'period' &&
                _period(value is Map ? value['option'] : value)) {
              _mark(item['date'], value is Map ? value['option'] : value);
            } else {
              ignored++;
            }
          } else if (item['period'] == true ||
              _period(b is Map ? b['value'] : b)) {
            _mark(item['date'], b is Map ? b['value'] : b);
          } else {
            ignored++;
          }
        });
      }
    } else {
      final lines = const LineSplitter().convert(text);
      if (lines.isEmpty || lines.length > 50001) throw const FormatException();
      final sep = lines.first.contains('\t')
          ? '\t'
          : lines.first.contains(';')
          ? ';'
          : ',';
      final names = _fields(
        lines.first,
        sep,
      ).map((v) => v.toLowerCase().replaceAll(RegExp('[ _-]'), '')).toList();
      if (names.toSet().length != names.length) throw const FormatException();
      String? field(List<String> options) =>
          options.where(names.contains).firstOrNull;
      final dateKey = field(['date', 'дата']);
      final category = field(['category', 'категория']);
      final value = field(['value', 'detail', 'type', 'значение']);
      final flow = field([
        'bleeding',
        'flow',
        'period',
        'menstruation',
        'isperiod',
        'type',
        'event',
        'событие',
      ]);
      final daily = dateKey != null && category != null && value != null;
      final start = names.indexWhere(
        (v) => const {
          'periodstartdate',
          'periodstart',
          'startdate',
          'cyclestart',
          'cyclestartdate',
          'dateofperiodstart',
          'датаначала',
          'датаначаламенструации',
        }.contains(v),
      );
      // Drip's own export: one row per day, bleeding.value 0 (spotting) to 3.
      final drip = dateKey != null && names.contains('bleeding.value');
      if (!drip &&
          !daily &&
          (dateKey == null || flow == null || category != null) &&
          start < 0) {
        throw const FormatException();
      }
      format = drip
          ? 'Drip CSV'
          : daily
          ? 'Clue CSV'
          : names.contains('excludefromprediction')
          ? 'NearHer CSV'
          : 'Flo / CSV';
      for (final (index, line) in lines.skip(1).indexed) {
        if (line.trim().isEmpty) continue;
        _attempt(index + 2, () {
          final cells = _fields(line, sep);
          if (cells.length != names.length) throw const FormatException();
          final record = Map.fromIterables(names, cells);
          if (drip) {
            final warm = double.tryParse(
              (record['temperature.value'] ?? '').trim(),
            );
            if (warm != null &&
                warm >= 35 &&
                warm <= 40 &&
                record['temperature.exclude']?.trim().toLowerCase() != 'true') {
              final day = externalDay(record[dateKey]);
              if (day.year >= 1900 && !day.isAfter(today)) {
                temperatures[iso(day)] = (warm * 100).round() / 100;
              }
            }
            final level = record['bleeding.value']!.trim();
            if (level.isEmpty ||
                level == '0' ||
                record['bleeding.exclude']?.trim().toLowerCase() == 'true') {
              ignored++;
              return;
            }
            final name = const {
              '1': 'light',
              '2': 'medium',
              '3': 'heavy',
            }[level];
            if (name == null) throw const FormatException();
            _mark(record[dateKey], name);
            return;
          }
          if (daily) {
            if ([
                  'period',
                  'bleeding',
                  'menstruation',
                  'менструация',
                ].contains(record[category]!.toLowerCase()) &&
                _period(record[value])) {
              _mark(record[dateKey], record[value]);
            } else {
              ignored++;
            }
            return;
          }
          if (start < 0) {
            final f = record[flow]!.toLowerCase().replaceAll(' ', '_');
            if (['period_start', 'начало_менструации'].contains(f)) {
              _mark(record[dateKey]);
              startsOnly++;
            } else if (_period(f)) {
              _mark(record[dateKey], record[flow]);
            } else {
              ignored++;
            }
            return;
          }
          _span(
            cells[start],
            record[field([
              'periodenddate',
              'enddate',
              'periodend',
              'датаокончания',
              'датаокончанияменструации',
            ])],
            record[field([
              'periodlength',
              'bleedinglength',
              'periodduration',
              'длительностьменструации',
            ])],
            add,
            own: format == 'NearHer CSV',
            skip: bool.parse(
              record['excludefromprediction'] ?? 'false',
              caseSensitive: false,
            ),
          );
        });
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
