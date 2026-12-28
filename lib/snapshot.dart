import 'dart:convert';

import 'cycle.dart';

class Snapshot {
  final String published;
  final String? phase, status, start, end;
  final List<String> requests;
  bool isForDay(DateTime day) =>
      civil(DateTime.parse(published).toLocal()) == civil(day);
  Snapshot._(
    this.published,
    this.phase,
    this.status,
    this.start,
    this.end,
    this.requests,
  );
  static Snapshot parse(String input) {
    if (input.length > 16384) throw const FormatException();
    final x = jsonDecode(input);
    const allowed = {
      'schemaVersion',
      'publishedAt',
      'sharingEnabled',
      'phase',
      'dayStatus',
      'nextPeriodWindow',
      'careChecklist',
    };
    if (x is! Map<String, dynamic> ||
        !allowed.containsAll(x.keys) ||
        x['schemaVersion'] != 1 ||
        x['sharingEnabled'] != true) {
      throw const FormatException();
    }
    final t = x['publishedAt'];
    if (t is! String ||
        !RegExp(
          r'^\d{4}-\d\d-\d\dT(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d(?:\.\d{1,3})?Z$',
        ).hasMatch(t)) {
      throw const FormatException();
    }
    date(t.substring(0, 10));
    final p = x['phase'],
        s = x['dayStatus'],
        w = x['nextPeriodWindow'],
        c = x['careChecklist'] ?? [];
    if ((p != null && !phases.containsKey(p)) ||
        (s != null && !moods.containsKey(s)) ||
        c is! List ||
        c.length > 5 ||
        !c.every(care.containsKey)) {
      throw const FormatException();
    }
    if (w != null &&
        (w is! Map ||
            w.length != 2 ||
            w['startDate'] is! String ||
            w['endDate'] is! String ||
            date(w['startDate']).isAfter(date(w['endDate'])))) {
      throw const FormatException();
    }
    if (p == null && s == null && w == null && c.isEmpty) {
      throw const FormatException();
    }
    return Snapshot._(
      t,
      p,
      s,
      w?['startDate'],
      w?['endDate'],
      List.unmodifiable(c.cast<String>()),
    );
  }

  static String make(
    Rhythm r,
    String? status,
    Set<String> fields,
    DateTime now, {
    Iterable<String> requests = const [],
  }) {
    final allowedRequests = requests.where(care.containsKey).toSet().toList();
    final out = <String, dynamic>{
      'schemaVersion': 1,
      'sharingEnabled': true,
      'publishedAt': '${now.toUtc().toIso8601String().split('.').first}Z',
      if (fields.contains('phase') && r.day != null) 'phase': r.phase,
      if (fields.contains('dayStatus') && status != null) 'dayStatus': status,
      if (fields.contains('careChecklist') && allowedRequests.isNotEmpty)
        'careChecklist': allowedRequests,
      if (fields.contains('nextPeriodWindow') && r.window != null)
        'nextPeriodWindow': r.window,
    };
    if (out.length == 3) throw const FormatException();
    return jsonEncode(out);
  }
}

List<String> frames(String data, {int size = 180}) {
  if (size < 40 || data.isEmpty || data.length > 16384) {
    throw const FormatException();
  }
  final n = (data.length / size).ceil();
  return List.generate(
    n,
    (i) =>
        'cpair-qr:v1:${i + 1}/$n:${data.substring(i * size, ((i + 1) * size).clamp(0, data.length))}',
  );
}

class Assembly {
  final parts = <int, String>{};
  int? total;
  Iterable<int> get missing sync* {
    for (int i = 1; i <= (total ?? 0); i++) {
      if (!parts.containsKey(i)) yield i;
    }
  }

  Assembly copy() => Assembly()
    ..total = total
    ..parts.addAll(parts);
  String? add(String raw) {
    final match = RegExp(r'^cpair-qr:v1:(\d{1,3})/(\d{1,3}):(.+)$')
        .firstMatch(raw.trim());
    if (match == null) throw const FormatException();
    final i = int.parse(match[1]!), n = int.parse(match[2]!), chunk = match[3]!;
    if (i < 1 ||
        i > n ||
        n > 410 ||
        chunk.length > 2048 ||
        (total != null && total != n) ||
        (parts[i] != null && parts[i] != chunk)) {
      throw const FormatException();
    }
    if (!parts.containsKey(i) &&
        parts.values.fold<int>(chunk.length, (a, b) => a + b.length) > 16384) {
      throw const FormatException();
    }
    total = n;
    parts[i] = chunk;
    return parts.length == n
        ? List.generate(n, (k) => parts[k + 1]!).join()
        : null;
  }
}
