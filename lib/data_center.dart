import 'dart:convert';

import 'care_collection.dart';
import 'cycle.dart';
import 'ferritin.dart';
import 'journal.dart';
import 'meds.dart';
import 'visit_prep.dart';
import 'visits.dart';

/// Categories the data centre can preview and delete.
enum DataKind { diary, cycle, mood, habits, plans, ferritin, meds, pair, visit }

const dataKindLabels = {
  DataKind.diary: 'Дневник',
  DataKind.cycle: 'Отметки цикла',
  DataKind.mood: 'Настроение дня',
  DataKind.habits: 'Привычки',
  DataKind.plans: 'Личные даты',
  DataKind.ferritin: 'Ферритин',
  DataKind.meds: 'Лекарства и добавки',
  DataKind.pair: 'Пара и забота',
  DataKind.visit: 'Визит к врачу',
};

const dataKindHints = {
  DataKind.diary: 'Боль, настроение, сон, метки, заметки',
  DataKind.cycle: 'Дни менструации, паузы и исключения из прогноза',
  DataKind.mood: 'Короткая отметка самочувствия на день',
  DataKind.habits: 'Отметки выполнения привычек',
  DataKind.plans: 'Личные события и планы по датам',
  DataKind.ferritin: 'Анализы, добавки, симптомы и карточки',
  DataKind.meds: 'Курсы, схема приёма и отметки',
  DataKind.pair: 'Общие даты, практики и избранные идеи',
  DataKind.visit: 'Дата визита, вопросы и история приёмов',
};

/// Inclusive civil-day range. A period without bounds means all time.
class DataPeriod {
  const DataPeriod({this.from, this.to});

  final DateTime? from, to;

  bool get all => from == null && to == null;

  factory DataPeriod.lastDays(DateTime today, int days) {
    if (days < 1) throw ArgumentError.value(days, 'days', 'must be positive');
    final end = civil(today);
    return DataPeriod(
      from: end.subtract(Duration(days: days - 1)),
      to: end,
    );
  }

  bool includes(String day) {
    final d = date(day);
    if (from != null && d.isBefore(civil(from!))) return false;
    if (to != null && d.isAfter(civil(to!))) return false;
    return true;
  }

  bool _safeIncludes(String day) {
    try {
      return includes(day);
    } on FormatException {
      return false;
    }
  }

  bool _matches(String day) => all || _safeIncludes(day);

  bool _prefixIncludes(String value) {
    if (all) return true;
    if (value.length < 10) return false;
    return _safeIncludes(value.substring(0, 10));
  }
}

class DataCount {
  const DataCount(this.kind, this.count);
  final DataKind kind;
  final int count;
}

class DataPreview {
  const DataPreview(this.items);
  final List<DataCount> items;

  int get total => items.fold(0, (sum, item) => sum + item.count);
  bool get empty => total == 0;
}

int _collectionCount(CareCollection collection) =>
    collection.tried.length + collection.saved.length;

int _ferritinCount(FerritinData f, DataPeriod period) {
  var count =
      f.readings.where((r) => period._matches(r.date)).length +
      f.supplements.where((s) => period._matches(s.startedOn)).length +
      f.checks.keys.where(period._matches).length;
  if (period.all) {
    count +=
        f.modes.length +
        f.readCards.length +
        f.usefulCards.length +
        (f.clots ? 1 : 0) +
        (f.frequentChange ? 1 : 0);
  }
  return count;
}

int _pairCount(Journal j, DataPeriod period) {
  var count =
      j.partnerDates.values.where(period._matches).length +
      j.practice.where(period._prefixIncludes).length;
  if (period.all) {
    count +=
        j.requests.length +
        (j.requestDay != null ? 1 : 0) +
        j.chapters.length +
        _collectionCount(j.ownerCollection) +
        _collectionCount(j.partnerCollection);
  } else if (j.requestDay != null && period._safeIncludes(j.requestDay!)) {
    count += 1 + j.requests.length;
  }
  return count;
}

int _prepCount(VisitPrepData visit, DataPeriod period) {
  if (period.all) {
    return visit.questions.length + (visit.visitDay == null ? 0 : 1);
  }
  final day = visit.visitDay;
  if (day != null && period._safeIncludes(day)) {
    return visit.questions.length + 1;
  }
  return 0;
}

int _visitsCount(VisitLogData visits, DataPeriod period) {
  if (period.all) return visits.records.length;
  return visits.records
      .where((record) => period._safeIncludes(record.day))
      .length;
}

int _medsCount(MedData data, DataPeriod period) {
  if (period.all) {
    return data.meds.fold(0, (sum, med) => sum + 1 + med.taken.length);
  }
  var count = 0;
  for (final med in data.meds) {
    if (period._matches(med.startOn)) {
      count += 1 + med.taken.length;
    } else {
      count += med.taken.where(period._matches).length;
    }
  }
  return count;
}

int _deleteMeds(MedData data, DataPeriod period) {
  if (period.all) {
    final removed = _medsCount(data, period);
    data.clear();
    return removed;
  }
  var removed = 0;
  final kept = <Med>[];
  for (final med in data.meds) {
    if (period._matches(med.startOn)) {
      removed += 1 + med.taken.length;
    } else {
      final before = med.taken.length;
      med.taken.removeWhere(period._matches);
      removed += before - med.taken.length;
      kept.add(med);
    }
  }
  data.meds
    ..clear()
    ..addAll(kept);
  return removed;
}

bool _pauseRangeMatches(PauseRange range, DataPeriod period) {
  if (period.all) return true;
  if (period.from != null && range.end.isBefore(civil(period.from!))) {
    return false;
  }
  if (period.to != null && range.start.isAfter(civil(period.to!))) {
    return false;
  }
  return true;
}

int dataKindCount(Journal j, DataKind kind, DataPeriod period) {
  return switch (kind) {
    DataKind.diary => j.entries.keys.where(period._matches).length,
    DataKind.cycle =>
      [...j.days, ...j.excluded].where(period._matches).length +
          j.pauseRanges
              .where((range) => _pauseRangeMatches(range, period))
              .length,
    DataKind.mood => j.feelings.keys.where(period._matches).length,
    DataKind.habits => j.habits.where(period._prefixIncludes).length,
    DataKind.plans => j.dates.values.where(period._matches).length,
    DataKind.ferritin => _ferritinCount(j.ferritin, period),
    DataKind.meds => _medsCount(j.meds, period),
    DataKind.pair => _pairCount(j, period),
    DataKind.visit =>
      _prepCount(j.visitPrep, period) + _visitsCount(j.visits, period),
  };
}

/// Counts every record in the selected categories that falls into [period].
/// Categories with zero matches are omitted from the preview.
DataPreview previewData(Journal j, Set<DataKind> kinds, DataPeriod period) {
  final items = <DataCount>[];
  for (final kind in DataKind.values) {
    if (!kinds.contains(kind)) continue;
    final count = dataKindCount(j, kind, period);
    if (count > 0) items.add(DataCount(kind, count));
  }
  return DataPreview(items);
}

int dataSizeBytes(Journal j) => utf8.encode(jsonEncode(j.json())).length;

int _deleteFerritin(FerritinData f, DataPeriod period) {
  var removed = 0;

  final readings = f.readings.where((r) => period._matches(r.date)).toList();
  f.readings.removeWhere((r) => period._matches(r.date));
  removed += readings.length;

  final supplements = f.supplements
      .where((s) => period._matches(s.startedOn))
      .toList();
  f.supplements.removeWhere((s) => period._matches(s.startedOn));
  removed += supplements.length;

  final checkDays = f.checks.keys.where(period._matches).toList();
  for (final day in checkDays) {
    f.checks.remove(day);
  }
  removed += checkDays.length;

  if (period.all) {
    removed += f.modes.length;
    f.modes.clear();
    removed += f.readCards.length;
    f.readCards.clear();
    removed += f.usefulCards.length;
    f.usefulCards.clear();
    if (f.clots) removed++;
    f.clots = false;
    if (f.frequentChange) removed++;
    f.frequentChange = false;
  }
  return removed;
}

int _deletePair(Journal j, DataPeriod period) {
  var removed = 0;

  final partnerDates = j.partnerDates.entries
      .where((e) => period._matches(e.value))
      .map((e) => e.key)
      .toList();
  for (final key in partnerDates) {
    j.partnerDates.remove(key);
  }
  removed += partnerDates.length;

  final practices = j.practice.where(period._prefixIncludes).toList();
  j.practice.removeAll(practices);
  removed += practices.length;

  if (period.all) {
    removed += j.requests.length + (j.requestDay != null ? 1 : 0);
    j.requests.clear();
    j.requestDay = null;
  } else if (j.requestDay != null && period._safeIncludes(j.requestDay!)) {
    removed += 1 + j.requests.length;
    j.requests.clear();
    j.requestDay = null;
  }

  if (period.all) {
    removed += j.chapters.length;
    j.chapters.clear();
    removed += _collectionCount(j.ownerCollection);
    j.ownerCollection.clear();
    removed += _collectionCount(j.partnerCollection);
    j.partnerCollection.clear();
    j.partnerCollection.credit(j.partnerCredit);
  }
  return removed;
}

/// Deletes only the selected categories inside [period]. Returns the number of
/// stored records removed; it matches [previewData] for the same arguments.
int deleteData(Journal j, Set<DataKind> kinds, DataPeriod period) {
  var removed = 0;
  for (final kind in DataKind.values) {
    if (!kinds.contains(kind)) continue;
    switch (kind) {
      case DataKind.diary:
        final keys = j.entries.keys.where(period._matches).toList();
        for (final key in keys) {
          j.entries.remove(key);
        }
        removed += keys.length;
      case DataKind.cycle:
        final days = j.days.where(period._matches).toList();
        j.days.removeAll(days);
        final excluded = j.excluded.where(period._matches).toList();
        j.excluded.removeAll(excluded);
        final ranges = j.pauseRanges
            .where((range) => _pauseRangeMatches(range, period))
            .length;
        j.pauseRanges.removeWhere((range) => _pauseRangeMatches(range, period));
        removed += days.length + excluded.length + ranges;
      case DataKind.mood:
        final keys = j.feelings.keys.where(period._matches).toList();
        for (final key in keys) {
          j.feelings.remove(key);
        }
        removed += keys.length;
      case DataKind.habits:
        final marks = j.habits.where(period._prefixIncludes).toList();
        j.habits.removeAll(marks);
        removed += marks.length;
      case DataKind.plans:
        final keys = j.dates.entries
            .where((e) => period._matches(e.value))
            .map((e) => e.key)
            .toList();
        for (final key in keys) {
          j.dates.remove(key);
        }
        removed += keys.length;
      case DataKind.ferritin:
        removed += _deleteFerritin(j.ferritin, period);
      case DataKind.meds:
        removed += _deleteMeds(j.meds, period);
      case DataKind.pair:
        removed += _deletePair(j, period);
      case DataKind.visit:
        if (period.all) {
          removed += _prepCount(j.visitPrep, period);
          j.visitPrep.clear();
          removed += j.visits.records.length;
          j.visits.clear();
        } else {
          final day = j.visitPrep.visitDay;
          if (day != null && period._safeIncludes(day)) {
            removed += _prepCount(j.visitPrep, period);
            j.visitPrep.clear();
          }
          final drop = j.visits.records
              .where((record) => period._safeIncludes(record.day))
              .map((record) => record.id)
              .toList();
          for (final id in drop) {
            if (j.visits.remove(id) != null) removed += 1;
          }
        }
    }
  }
  return removed;
}

/// In-memory snapshot of the categories touched by one deletion. A new deletion
/// replaces the previous snapshot, so undo never crosses separate operations.
class DataUndo {
  DataUndo._(this._categories);

  final Map<DataKind, Object?> _categories;

  factory DataUndo.capture(Journal j, Set<DataKind> kinds) {
    final state = <DataKind, Object?>{};
    for (final kind in DataKind.values) {
      if (!kinds.contains(kind)) continue;
      state[kind] = switch (kind) {
        DataKind.diary => jsonDecode(jsonEncode(j.entries)),
        DataKind.cycle => (
          Set<String>.from(j.days),
          Set<String>.from(j.excluded),
          List<PauseRange>.from(j.pauseRanges),
        ),
        DataKind.mood => Map<String, String>.from(j.feelings),
        DataKind.habits => Set<String>.from(j.habits),
        DataKind.plans => Map<String, String>.from(j.dates),
        DataKind.ferritin => jsonDecode(jsonEncode(j.ferritin.json())),
        DataKind.meds => jsonDecode(jsonEncode(j.meds.json())),
        DataKind.visit => (
          prep: jsonDecode(jsonEncode(j.visitPrep.json())),
          visits: jsonDecode(jsonEncode(j.visits.json())),
        ),
        DataKind.pair => (
          partnerDates: Map<String, String>.from(j.partnerDates),
          practice: Set<String>.from(j.practice),
          chapters: Set<String>.from(j.chapters),
          requests: Set<String>.from(j.requests),
          requestDay: j.requestDay,
          ownerCollection: j.ownerCollection.json(),
          partnerCollection: j.partnerCollection.json(),
        ),
      };
    }
    return DataUndo._(state);
  }

  void restore(Journal j) {
    for (final entry in _categories.entries) {
      switch (entry.key) {
        case DataKind.diary:
          final stored = Map<String, dynamic>.from(entry.value as Map);
          j.entries
            ..clear()
            ..addAll(
              stored.map(
                (day, row) => MapEntry(
                  day,
                  Map<String, dynamic>.from(row as Map<String, dynamic>),
                ),
              ),
            );
        case DataKind.cycle:
          final (days, excluded, ranges) =
              entry.value as (Set<String>, Set<String>, List<PauseRange>);
          j.days
            ..clear()
            ..addAll(days);
          j.excluded
            ..clear()
            ..addAll(excluded);
          j.pauseRanges
            ..clear()
            ..addAll(ranges);
        case DataKind.mood:
          j.feelings
            ..clear()
            ..addAll(entry.value as Map<String, String>);
        case DataKind.habits:
          j.habits
            ..clear()
            ..addAll(entry.value as Set<String>);
        case DataKind.plans:
          j.dates
            ..clear()
            ..addAll(entry.value as Map<String, String>);
        case DataKind.ferritin:
          j.ferritin.clear();
          j.ferritin.restore(entry.value);
        case DataKind.meds:
          j.meds.clear();
          j.meds.restore(entry.value);
        case DataKind.visit:
          final stored =
              entry.value
                  as ({Map<String, dynamic> prep, Map<String, dynamic> visits});
          j.visitPrep.clear();
          j.visitPrep.restore(stored.prep);
          j.visits.clear();
          j.visits.restore(stored.visits);
        case DataKind.pair:
          final stored =
              entry.value
                  as ({
                    Map<String, String> partnerDates,
                    Set<String> practice,
                    Set<String> chapters,
                    Set<String> requests,
                    String? requestDay,
                    Map<String, dynamic> ownerCollection,
                    Map<String, dynamic> partnerCollection,
                  });
          j.partnerDates
            ..clear()
            ..addAll(stored.partnerDates);
          j.practice
            ..clear()
            ..addAll(stored.practice);
          j.chapters
            ..clear()
            ..addAll(stored.chapters);
          j.requests
            ..clear()
            ..addAll(stored.requests);
          j.requestDay = stored.requestDay;
          j.ownerCollection.clear();
          j.ownerCollection.restore(stored.ownerCollection);
          j.partnerCollection.clear();
          j.partnerCollection.restore(stored.partnerCollection);
          j.partnerCollection.credit(j.partnerCredit);
      }
    }
  }
}
