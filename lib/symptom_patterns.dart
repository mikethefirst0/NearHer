import 'cycle.dart';
import 'journal.dart';
import 'weekly.dart' show phaseOn;

/// Cycle phases in the order shown on the symptom patterns screen.
const symptomPhaseKeys = ['menstrual', 'follicular', 'ovulation', 'luteal'];

/// One symptom (a PMS sign, strong pain or low mood) with the civil days it
/// was marked on, grouped by cycle phase.
class SymptomPattern {
  SymptomPattern(this.id, this.label, Map<String, Iterable<DateTime>> days)
    : daysByPhase = Map.unmodifiable({
        for (final e in days.entries)
          if (e.value.isNotEmpty)
            e.key: List<DateTime>.unmodifiable(
              e.value.toSet().toList()..sort(),
            ),
      });

  final String id;
  final String label;
  final Map<String, List<DateTime>> daysByPhase;

  int countIn(String phase) => daysByPhase[phase]?.length ?? 0;

  int get total => daysByPhase.values.fold(0, (sum, d) => sum + d.length);

  int get phasedTotal =>
      symptomPhaseKeys.fold(0, (sum, phase) => sum + countIn(phase));

  int get unphased => countIn('unknown');

  List<DateTime> get allDays {
    final days = [for (final list in daysByPhase.values) ...list]..sort();
    return List.unmodifiable(days);
  }

  /// Known phases with the highest number of marked days, in fixed order.
  /// Empty when no marked day has a known phase.
  List<String> get topPhases {
    var max = 0;
    for (final phase in symptomPhaseKeys) {
      final n = countIn(phase);
      if (n > max) max = n;
    }
    if (max == 0) return const [];
    return List.unmodifiable([
      for (final phase in symptomPhaseKeys)
        if (countIn(phase) == max) phase,
    ]);
  }

  bool get tied => topPhases.length > 1;
}

/// The two most frequent symptoms of one phase, for the overview block.
class PhasePatternNote {
  const PhasePatternNote(this.phase, this.items);

  final String phase;
  final List<(String, int)> items;
}

/// Calm, local-only view of how diary symptoms line up with cycle phases.
/// Nothing is stored: every run is derived from the diary as it is now.
class SymptomPatterns {
  SymptomPatterns._({
    required this.today,
    required this.span,
    required this.symptoms,
    required this.markedTotal,
    required this.daysWithSymptoms,
    required this.daysWithPhase,
    required this.phaseNotes,
  });

  factory SymptomPatterns(Journal j, DateTime today, {int? span}) {
    if (span != null && span <= 0) {
      throw ArgumentError.value(span, 'span', 'must be positive');
    }
    final limit = civil(today);
    final rhythm = j.rhythm(limit);
    final definitions = <(String, String)>[
      for (final sign in pmsSigns.entries) ('pms:${sign.key}', sign.value),
      ('pain', 'Сильная боль'),
      ('mood', 'Низкое настроение'),
    ];
    final rank = {
      for (var i = 0; i < definitions.length; i++) definitions[i].$1: i,
    };
    final labels = {for (final d in definitions) d.$1: d.$2};
    final marks = <String, Map<String, Set<DateTime>>>{};
    final symptomDays = <DateTime>{};
    final phaseDays = <DateTime>{};

    void mark(String id, DateTime day, String phase) {
      marks.putIfAbsent(id, () => {}).putIfAbsent(phase, () => {}).add(day);
      symptomDays.add(day);
      if (phase != 'unknown') phaseDays.add(day);
    }

    for (final row in j.entries.entries) {
      final DateTime day;
      try {
        day = date(row.key);
      } on FormatException {
        continue;
      }
      final away = limit.difference(day).inDays;
      if (away < 0) continue;
      if (span != null && away >= span) continue;
      final phase = phaseOn(day, rhythm);
      final entry = row.value;
      final pms = entry['pms'];
      if (pms is List) {
        final seen = <String>{};
        for (final item in pms) {
          if (item is! String) continue;
          final id = 'pms:$item';
          if (!labels.containsKey(id) || !seen.add(id)) continue;
          mark(id, day, phase);
        }
      }
      final pain = entry['pain'];
      if (pain is num && pain >= 4) mark('pain', day, phase);
      final mood = entry['mood'];
      if (mood is num && mood <= 2) mark('mood', day, phase);
    }

    final totals = {
      for (final e in marks.entries)
        e.key: e.value.values.fold<int>(0, (sum, d) => sum + d.length),
    };
    final ids = marks.keys.toList()
      ..sort((a, b) {
        final byTotal = totals[b]!.compareTo(totals[a]!);
        if (byTotal != 0) return byTotal;
        return rank[a]!.compareTo(rank[b]!);
      });
    final symptoms = [
      for (final id in ids)
        SymptomPattern(id, labels[id]!, {
          for (final phase in marks[id]!.keys) phase: marks[id]![phase]!,
        }),
    ];
    final markedTotal = symptoms.fold<int>(0, (sum, s) => sum + s.total);
    final phaseNotes = <PhasePatternNote>[];
    for (final phase in symptomPhaseKeys) {
      final counts =
          <(String, int)>[
            for (final id in ids)
              if ((marks[id]![phase]?.length ?? 0) > 0)
                (id, marks[id]![phase]!.length),
          ]..sort((a, b) {
            final byCount = b.$2.compareTo(a.$2);
            if (byCount != 0) return byCount;
            return rank[a.$1]!.compareTo(rank[b.$1]!);
          });
      if (counts.isNotEmpty) {
        phaseNotes.add(
          PhasePatternNote(phase, [
            for (final c in counts.take(2)) (labels[c.$1]!, c.$2),
          ]),
        );
      }
    }

    return SymptomPatterns._(
      today: limit,
      span: span,
      symptoms: List.unmodifiable(symptoms),
      markedTotal: markedTotal,
      daysWithSymptoms: symptomDays.length,
      daysWithPhase: phaseDays.length,
      phaseNotes: List.unmodifiable(phaseNotes),
    );
  }

  final DateTime today;
  final int? span;
  final List<SymptomPattern> symptoms;

  /// All symptom marks on days with and without a known cycle phase.
  final int markedTotal;
  final int daysWithSymptoms;

  /// Days with counted symptoms that also have a known cycle phase.
  final int daysWithPhase;
  final List<PhasePatternNote> phaseNotes;

  bool get empty => symptoms.isEmpty;

  bool get hasPhaseContext => daysWithPhase > 0;
}
