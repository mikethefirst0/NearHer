import 'dart:convert';

import 'cycle.dart';
import 'journal.dart';

// Read-only projection for fixtures. Never reads a device file or writes the store.
Journal projectLegacy(String input) {
  if (input.length > 1048576) throw const FormatException();
  final raw = jsonDecode(input);
  if (raw is! Map || raw['cycles'] is! String) throw const FormatException();
  final records = jsonDecode(raw['cycles']);
  if (records is! List || records.length > 2000) throw const FormatException();
  final j = Journal();
  for (final record in records) {
    if (record is! Map ||
        record['startDate'] is! String ||
        record['periodLength'] is! int ||
        record['cycleLength'] is! int) {
      throw const FormatException();
    }
    final d = date(record['startDate']);
    final n = record['periodLength'] as int;
    if (n < 1 || n > 366) throw const FormatException();
    if (record['excludeFromPrediction'] == true) j.excluded.add(iso(d));
    for (int i = 0; i < n; i++) {
      if (!j.days.add(iso(d.add(Duration(days: i))))) {
        throw const FormatException();
      }
    }
  }
  return j;
}
