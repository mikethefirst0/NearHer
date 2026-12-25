import 'dart:convert';
import 'dart:io';

import 'package:nearher/cycle.dart';
import 'package:nearher/envelope.dart';
import 'package:nearher/snapshot.dart';

Future<void> main() async {
  final fixture = File(
    '../cycle-pair/crates/cycle-core/tests/vectors/v1_envelope.json',
  );
  final v = jsonDecode(await fixture.readAsString());
  final payload = await openEnvelope(
    jsonEncode(v['envelope']),
    v['pairingCode'],
  );
  if (Snapshot.parse(payload).phase != v['snapshot']['phase']) {
    throw StateError('Legacy envelope phase mismatch');
  }
  final day = DateTime.utc(2026, 12, 25);
  final data = Snapshot.make(Rhythm([iso(day)], day), 'low_energy', {
    'phase',
    'dayStatus',
    'nextPeriodWindow',
  }, day);
  final res = await Process.run('node', [
    'tool/v1.cjs',
    jsonEncode(frames(data, size: 60)),
  ]);
  if (res.exitCode != 0) {
    throw StateError('v1 rejected Flutter QR or reference sources unavailable');
  }
  final reply = jsonDecode(res.stdout);
  final a = Assembly();
  String? received;
  for (final frame in reply['frames']) {
    received = a.add(frame);
  }
  final s = Snapshot.parse(received!);
  if (s.status != 'need_hugs' ||
      s.requests.single != 'warm_tea' ||
      s.phase != 'luteal') {
    throw StateError('Unexpected v1 response');
  }
  for (final test in reply['cases']) {
    final marks = <String>[iso(day)];
    var cursor = day;
    for (final n in test['intervals']) {
      cursor = cursor.subtract(Duration(days: n));
      marks.add(iso(cursor));
    }
    final r = Rhythm(marks, day);
    if (r.typical != test['median'] || r.typicalPeriod != test['duration']) {
      throw StateError('Median mismatch');
    }
  }
  stdout.writeln(
    'v1 QR both directions OK; ${reply['cases'].length} median fixtures OK',
  );
}
