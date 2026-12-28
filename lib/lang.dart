import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart' as m;
import 'package:material_ui/material_ui.dart' hide Text;

import 'lang_core.dart';

export 'lang_core.dart';

/// Interface language. Source strings stay Russian everywhere in the code;
/// English is substituted only at the moment text is shown.
String Function() systemLanguage = () =>
    PlatformDispatcher.instance.locale.languageCode;
const languages = {'system': 'Как в системе', 'ru': 'Русский', 'en': 'English'};
bool resolveEnglish(String choice) =>
    choice == 'en' || (choice != 'ru' && systemLanguage() != 'ru');

/// Drop-in replacement for the Material text widget that translates on build,
/// so `const Text('…')` keeps working unchanged across the app.
class Text extends StatelessWidget {
  const Text(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
  });
  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  @override
  Widget build(BuildContext context) => m.Text(
    tr(data),
    style: style,
    textAlign: textAlign,
    softWrap: softWrap,
    overflow: overflow,
    textScaler: textScaler,
    maxLines: maxLines,
    semanticsLabel: semanticsLabel == null ? null : tr(semanticsLabel!),
  );
}

/// Text typed by the user: shown exactly as stored, never translated.
class Plain extends StatelessWidget {
  const Plain(this.data, {super.key, this.style, this.maxLines, this.overflow});
  final String data;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  @override
  Widget build(BuildContext context) =>
      m.Text(data, style: style, maxLines: maxLines, overflow: overflow);
}

/// A value the user may have renamed: built-in names follow the interface
/// language, the user's own wording stays as typed.
String own(String value, Iterable<String> builtIn) =>
    builtIn.contains(value) ? tr(value) : value;

/// Marks every mounted element dirty so cached `const` subtrees pick up the
/// new language without losing navigation state.
void refreshLanguage() {
  void visit(Element e) {
    e.markNeedsBuild();
    e.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(visit);
}
