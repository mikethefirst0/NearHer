import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:nearher/cycle.dart';

/// The previous implementation, kept as the reference for the fast parser.
DateTime reference(String value) {
  final d = DateTime.parse(value);
  if (iso(d) != value) throw const FormatException();
  return civil(d);
}

void main() {
  test(
    'The fast day parser accepts and rejects exactly what the old one did',
    () {
      final random = Random(7);
      final samples = <String>[
        '2026-12-25',
        '2024-02-29',
        '2023-02-29',
        '2026-02-30',
        '2026-13-01',
        '2026-00-10',
        '2026-01-00',
        '2026-04-31',
        '0000-01-01',
        '0050-06-07',
        '9999-12-31',
        '2026-1-05',
        '2026-01-5',
        '20261225',
        '2026-12-25 ',
        ' 2026-12-25',
        '2026-12-25T10:00',
        '2026/12/25',
        '2026-12-2a',
        '-001-01-01',
        '+2026-12-25',
        '',
        'today',
        for (var i = 0; i < 4000; i++)
          '${(1900 + random.nextInt(250)).toString().padLeft(4, '0')}-'
              '${random.nextInt(15).toString().padLeft(2, '0')}-'
              '${random.nextInt(34).toString().padLeft(2, '0')}',
      ];
      var valid = 0;
      for (final s in samples) {
        DateTime? expected;
        try {
          expected = reference(s);
        } catch (_) {}
        if (expected == null) {
          expect(() => date(s), throwsFormatException, reason: s);
        } else {
          valid++;
          expect(date(s), expected, reason: s);
          expect(date(s).isUtc, isTrue);
        }
      }
      expect(valid, greaterThan(1000));
    },
  );
}
