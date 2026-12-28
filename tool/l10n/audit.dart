// Lists strings shown during tests that English mode would leave in Russian.
import 'dart:io';

import 'package:nearher/lang_core.dart';

void main() {
  english = true;
  final left = <String>{};
  var total = 0;
  for (final f in Directory('build/l10n-seen').listSync().whereType<File>()) {
    for (final line in f.readAsLinesSync()) {
      final s = line.replaceAll(r'\n', '\n').replaceAll(r'\\', '\\');
      total++;
      if (untranslated(tr(s))) left.add(line);
    }
  }
  File('build/l10n-left.txt').writeAsStringSync(left.join('\n'));
  stdout.writeln('seen $total, left ${left.length}');
}
