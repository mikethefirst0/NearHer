import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nearher/lang.dart';

// Tests describe the Russian source texts; the test host itself reports en_US.
// With L10N_AUDIT set, every shown string is collected for the coverage check.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  systemLanguage = () => 'ru';
  if (const bool.fromEnvironment('L10N_AUDIT')) {
    final seen = <String>{};
    audit = seen.add;
    tearDownAll(() {
      Directory('build/l10n-seen').createSync(recursive: true);
      File('build/l10n-seen/${DateTime.now().microsecondsSinceEpoch}-$pid.txt')
          .writeAsStringSync(
            seen
                .map((s) => s.replaceAll('\\', r'\\').replaceAll('\n', r'\n'))
                .join('\n'),
          );
    });
  }
  await testMain();
}
