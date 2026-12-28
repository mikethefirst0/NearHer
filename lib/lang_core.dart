import 'lang_en.dart';

/// Pure translation core: no Flutter imports, so tools can run it.
bool english = false;

/// Test and tooling hook: receives every source string before translation.
void Function(String)? audit;

final _cyrillic = RegExp('[А-Яа-яЁё]');
final _slot = RegExp(r'\{(\d+)\}');
final _cache = <String, String>{};
List<(RegExp, String)>? _patterns;

List<(RegExp, String)> _compile() {
  final keys = en.keys.where((k) => k.contains('{}')).toList()
    ..sort(
      (a, b) => b.replaceAll('{}', '').length - a.replaceAll('{}', '').length,
    );
  return [
    for (final k in keys)
      (
        RegExp(
          '^${k.split('{}').map(RegExp.escape).join('(.*?)')}\$',
          dotAll: true,
        ),
        en[k]!,
      ),
  ];
}

const _monthWords = {
  'января': 'January',
  'февраля': 'February',
  'марта': 'March',
  'апреля': 'April',
  'мая': 'May',
  'июня': 'June',
  'июля': 'July',
  'августа': 'August',
  'сентября': 'September',
  'октября': 'October',
  'ноября': 'November',
  'декабря': 'December',
  'янв': 'Jan',
  'фев': 'Feb',
  'мар': 'Mar',
  'апр': 'Apr',
  'июн': 'Jun',
  'июл': 'Jul',
  'авг': 'Aug',
  'сен': 'Sep',
  'окт': 'Oct',
  'ноя': 'Nov',
  'дек': 'Dec',
};
final _dayMonth = RegExp(
  '(\\d{1,2}) (${_monthWords.keys.join('|')})(?![а-яё])',
);

String _translate(String s) {
  final hit = en[s];
  if (hit != null) return hit;
  if (!_cyrillic.hasMatch(s)) return s;
  if (s.length > 2 && s.startsWith('«') && s.endsWith('»')) {
    return '“${tr(s.substring(1, s.length - 1))}”';
  }
  final dated = s.replaceAllMapped(
    _dayMonth,
    (m) => '${m[1]} ${_monthWords[m[2]]}',
  );
  if (dated != s) return tr(dated);
  String? partial;
  for (final (pattern, target) in _patterns ??= _compile()) {
    final match = pattern.firstMatch(s);
    if (match == null) continue;
    final result = target.replaceAllMapped(
      _slot,
      (h) => tr(match.group(int.parse(h[1]!) + 1)!),
    );
    if (!_cyrillic.hasMatch(result)) return result;
    partial ??= result;
  }
  final trimmed = s.trim();
  if (trimmed != s) return s.replaceFirst(trimmed, tr(trimmed));
  for (final sep in const ['\n', '   ·   ', ' · ', ', ', ': ', ' – ', ' ']) {
    final parts = s.split(sep);
    if (parts.length < 2) continue;
    final done = parts.map(tr).toList();
    if (!done.any(_cyrillic.hasMatch)) return done.join(sep);
  }
  return partial ?? s;
}

String _fixDayPlurals(String s) {
  if (!s.contains(' day')) return s;
  return s
      .replaceAllMapped(
        RegExp(r'\b(\d+) day\b'),
        (m) => '${m[1]} ${m[1] == '1' ? 'day' : 'days'}',
      )
      .replaceAllMapped(RegExp(r'\b1 days\b'), (_) => '1 day');
}

/// Russian source text to the active language.
String tr(String s) {
  audit?.call(s);
  if (!english || s.isEmpty) return s;
  if (_cache.length > 4000) _cache.clear();
  if (!_cyrillic.hasMatch(s)) return _cache[s] ??= _translate(s);
  return _cache[s] ??= _fixDayPlurals(_translate(s));
}

/// Decimal separator of the active language for an already formatted number.
String comma(String number) => english ? number : number.replaceAll('.', ',');

String? trn(String? s) => s == null ? null : tr(s);

/// Still untranslated after [tr]: used by the completeness test.
bool untranslated(String s) => _cyrillic.hasMatch(s);
