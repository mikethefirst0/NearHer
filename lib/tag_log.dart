import 'cycle.dart';
import 'journal.dart';

/// One tag aggregated across the diary. Days are civil days in ascending
/// order, without duplicates.
class TagStat {
  TagStat(this.label, Iterable<DateTime> days)
    : days = List.unmodifiable(days.toSet().toList()..sort());

  /// Spelling shown to the user: the one used most often.
  final String label;
  final List<DateTime> days;

  int get count => days.length;
  DateTime get first => days.first;
  DateTime get last => days.last;
}

class _TagGroup {
  final Set<DateTime> days = {};
  final Map<String, Set<DateTime>> spellings = {};

  void add(String label, DateTime day) {
    days.add(day);
    spellings.putIfAbsent(label, () => {}).add(day);
  }

  /// Most frequent spelling; ties go to the one used on the latest day, then
  /// to the alphabetically first one.
  String pickLabel() {
    final ranked = spellings.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.length.compareTo(a.value.length);
        if (byCount != 0) return byCount;
        final byLast = _latest(b.value).compareTo(_latest(a.value));
        if (byLast != 0) return byLast;
        final byLower = a.key.toLowerCase().compareTo(b.key.toLowerCase());
        return byLower != 0 ? byLower : a.key.compareTo(b.key);
      });
    return ranked.first.key;
  }

  static DateTime _latest(Set<DateTime> days) =>
      days.reduce((a, b) => a.isAfter(b) ? a : b);
}

/// Tag frequency computed from the diary on the fly: nothing extra is stored,
/// backed up or shared. Labels are grouped without case, future days and days
/// outside the optional [span] window are left out.
class TagInsights {
  TagInsights._(this.today, this.span, this.tags)
    : daysWithTags = {for (final tag in tags) ...tag.days}.length,
      markedTotal = tags.fold(0, (sum, tag) => sum + tag.count);

  factory TagInsights(Journal j, DateTime today, {int? span}) {
    if (span != null && span <= 0) {
      throw ArgumentError.value(span, 'span', 'must be positive');
    }
    final limit = civil(today);
    final groups = <String, _TagGroup>{};
    for (final entry in j.entries.entries) {
      final DateTime day;
      try {
        day = date(entry.key);
      } on FormatException {
        continue;
      }
      final away = limit.difference(day).inDays;
      if (away < 0) continue;
      if (span != null && away >= span) continue;
      final raw = entry.value['tags'];
      if (raw is! List) continue;
      for (final item in raw) {
        if (item is! String) continue;
        final label = item.trim();
        if (label.isEmpty) continue;
        groups.putIfAbsent(label.toLowerCase(), _TagGroup.new).add(label, day);
      }
    }
    final tags =
        [
          for (final group in groups.values)
            TagStat(group.pickLabel(), group.days),
        ]..sort((a, b) {
          final byCount = b.count.compareTo(a.count);
          if (byCount != 0) return byCount;
          final byLast = b.last.compareTo(a.last);
          if (byLast != 0) return byLast;
          return a.label.toLowerCase().compareTo(b.label.toLowerCase());
        });
    return TagInsights._(limit, span, List.unmodifiable(tags));
  }

  final DateTime today;

  /// Number of days counted back from [today]; `null` means all time.
  final int? span;
  final List<TagStat> tags;

  /// Days with at least one tag inside the window.
  final int daysWithTags;

  /// All tag marks inside the window; a day with several tags counts each.
  final int markedTotal;

  bool get empty => tags.isEmpty;
}

/// Copy of [entry] without [tag], matched without case. Other fields and other
/// tags stay as they are; an empty tag list is dropped. The source map is not
/// modified.
Map<String, dynamic> entryWithoutTag(Map<String, dynamic> entry, String tag) {
  final needle = tag.trim().toLowerCase();
  final result = Map<String, dynamic>.from(entry);
  final raw = result['tags'];
  if (raw is! List || needle.isEmpty) return result;
  final kept = <dynamic>[
    for (final item in raw)
      if (item is! String || item.trim().toLowerCase() != needle) item,
  ];
  if (kept.length == raw.length) return result;
  if (kept.isEmpty) {
    result.remove('tags');
  } else {
    result['tags'] = kept;
  }
  return result;
}
