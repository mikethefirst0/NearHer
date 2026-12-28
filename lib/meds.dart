import 'cycle.dart';

/// Limits shared by the model, the form and the data centre.
const maxMeds = 30;
const maxTakenPerMed = 1000;
const maxMedNameLength = 64;
const maxMedDoseLength = 48;
const maxMedNoteLength = 160;

final _medId = RegExp(r'^[A-Za-z0-9_-]{1,32}$');
final _medTime = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

String _cleanText(
  String value,
  String field,
  int maxLength, {
  bool required = false,
  bool allowNewlines = false,
}) {
  final clean = value.trim();
  if (required && clean.isEmpty) throw FormatException(field);
  if (clean.length > maxLength) throw FormatException(field);
  for (final unit in clean.codeUnits) {
    if (unit == 0x7f || (unit < 0x20 && !(allowNewlines && unit == 0x0a))) {
      throw FormatException(field);
    }
  }
  return clean;
}

String _cleanDate(String value, String field) {
  date(value);
  return value;
}

String _cleanTime(String value) {
  if (!_medTime.hasMatch(value)) throw const FormatException('time');
  return value;
}

bool isValidMedTime(String value) => _medTime.hasMatch(value);

bool isValidMedDate(String value) {
  try {
    date(value);
    return true;
  } on FormatException {
    return false;
  }
}

/// One medication or supplement course with its schedule and intake marks.
class Med {
  factory Med({
    required String id,
    required String name,
    String dose = '',
    required String time,
    bool alternate = false,
    required String startOn,
    String? endOn,
    String note = '',
    Iterable<String> taken = const [],
  }) {
    if (!_medId.hasMatch(id)) throw const FormatException('id');
    final cleanName = _cleanText(
      name,
      'name',
      maxMedNameLength,
      required: true,
    );
    final cleanDose = _cleanText(dose, 'dose', maxMedDoseLength);
    final cleanTime = _cleanTime(time);
    final cleanStart = _cleanDate(startOn, 'startOn');
    final String? cleanEnd = endOn == null || endOn.trim().isEmpty
        ? null
        : _cleanDate(endOn.trim(), 'endOn');
    if (cleanEnd != null && date(cleanEnd).isBefore(date(cleanStart))) {
      throw const FormatException('endOn');
    }
    final cleanNote = _cleanText(
      note,
      'note',
      maxMedNoteLength,
      allowNewlines: true,
    );
    final cleanTaken = <String>{};
    for (final day in taken) {
      cleanTaken.add(_cleanDate(day, 'taken'));
      if (cleanTaken.length > maxTakenPerMed) {
        throw const FormatException('taken');
      }
    }
    final ordered = cleanTaken.toList()..sort();
    return Med._(
      id: id,
      name: cleanName,
      dose: cleanDose,
      time: cleanTime,
      alternate: alternate,
      startOn: cleanStart,
      endOn: cleanEnd,
      note: cleanNote,
      taken: {...ordered},
    );
  }

  Med._({
    required this.id,
    required this.name,
    required this.dose,
    required this.time,
    required this.alternate,
    required this.startOn,
    required this.endOn,
    required this.note,
    required this.taken,
  });

  final String id;
  final String name;
  final String dose;
  final String time;
  final bool alternate;
  final String startOn;
  final String? endOn;
  final String note;
  final Set<String> taken;

  DateTime get start => date(startOn);
  DateTime? get end => endOn == null ? null : date(endOn!);

  bool isActiveOn(DateTime day) {
    final d = civil(day);
    final first = start;
    final last = end;
    return !d.isBefore(first) && (last == null || !d.isAfter(last));
  }

  bool isFinishedOn(DateTime day) {
    final last = end;
    return last != null && civil(day).isAfter(last);
  }

  bool scheduledOn(DateTime day) {
    final d = civil(day);
    if (!isActiveOn(d)) return false;
    if (!alternate) return true;
    return d.difference(start).inDays.isEven;
  }

  bool takenOn(DateTime day) => taken.contains(iso(day));

  /// Returns true when the stored mark changed.
  bool setTaken(DateTime day, bool value) {
    final key = iso(day);
    if (value) {
      if (taken.contains(key)) return false;
      if (taken.length >= maxTakenPerMed) throw const FormatException('taken');
      taken.add(key);
      return true;
    }
    return taken.remove(key);
  }

  /// Scheduled and marked days inside the last [days] days, clipped to the
  /// course and to days not after [today].
  ({int scheduled, int taken}) adherence(DateTime today, {int days = 30}) {
    if (days < 1) {
      throw ArgumentError.value(days, 'days', 'must be positive');
    }
    final last = civil(today);
    final windowStart = last.subtract(Duration(days: days - 1));
    final first = start;
    var cursor = windowStart.isBefore(first) ? first : windowStart;
    var scheduled = 0;
    var marked = 0;
    while (!cursor.isAfter(last)) {
      if (isActiveOn(cursor) &&
          (!alternate || cursor.difference(first).inDays.isEven)) {
        scheduled += 1;
        if (taken.contains(iso(cursor))) marked += 1;
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    return (scheduled: scheduled, taken: marked);
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'dose': dose,
    'time': time,
    'alternate': alternate,
    'startOn': startOn,
    'endOn': endOn,
    'note': note,
    'taken': taken.toList()..sort(),
  };

  factory Med.fromJson(Object? input) {
    if (input is! Map) throw const FormatException('med');
    const keys = {
      'id',
      'name',
      'dose',
      'time',
      'alternate',
      'startOn',
      'endOn',
      'note',
      'taken',
    };
    if (input.length != keys.length || !input.keys.every(keys.contains)) {
      throw const FormatException('med');
    }
    final id = input['id'];
    final name = input['name'];
    final dose = input['dose'];
    final time = input['time'];
    final alternate = input['alternate'];
    final startOn = input['startOn'];
    final endOn = input['endOn'];
    final note = input['note'];
    final taken = input['taken'];
    if (id is! String ||
        name is! String ||
        dose is! String ||
        time is! String ||
        alternate is! bool ||
        startOn is! String ||
        (endOn != null && endOn is! String) ||
        note is! String ||
        taken is! List) {
      throw const FormatException('med');
    }
    for (final day in taken) {
      if (day is! String) throw const FormatException('taken');
    }
    return Med(
      id: id,
      name: name,
      dose: dose,
      time: time,
      alternate: alternate,
      startOn: startOn,
      endOn: endOn as String?,
      note: note,
      taken: taken.cast<String>(),
    );
  }
}

int _byTimeThenName(Med a, Med b) {
  final byTime = a.time.compareTo(b.time);
  if (byTime != 0) return byTime;
  return a.name.toLowerCase().compareTo(b.name.toLowerCase());
}

/// All stored medication courses. Kept in the local journal only.
class MedData {
  final List<Med> meds = [];

  Med? byId(String id) {
    for (final med in meds) {
      if (med.id == id) return med;
    }
    return null;
  }

  bool _nameTaken(String name, {String? exceptId}) {
    final key = name.toLowerCase();
    return meds.any((m) => m.id != exceptId && m.name.toLowerCase() == key);
  }

  bool add(Med med) {
    if (meds.length >= maxMeds) return false;
    if (byId(med.id) != null) return false;
    if (_nameTaken(med.name)) return false;
    meds.add(med);
    return true;
  }

  bool update(Med med) {
    final index = meds.indexWhere((m) => m.id == med.id);
    if (index < 0) return false;
    if (_nameTaken(med.name, exceptId: med.id)) return false;
    meds[index] = med;
    return true;
  }

  /// Removes a course and returns it with its position for undo.
  ({Med med, int index})? remove(String id) {
    final index = meds.indexWhere((m) => m.id == id);
    if (index < 0) return null;
    return (med: meds.removeAt(index), index: index);
  }

  bool restoreMed(Med med, {int? index}) {
    if (meds.length >= maxMeds) return false;
    if (byId(med.id) != null) return false;
    if (_nameTaken(med.name)) return false;
    final at = index == null
        ? meds.length
        : index < 0
        ? 0
        : index > meds.length
        ? meds.length
        : index;
    meds.insert(at, med);
    return true;
  }

  bool setTaken(String id, DateTime day, bool value) {
    final med = byId(id);
    if (med == null) return false;
    return med.setTaken(day, value);
  }

  bool toggleTaken(String id, DateTime day) {
    final med = byId(id);
    if (med == null) return false;
    return med.setTaken(day, !med.takenOn(day));
  }

  /// Active courses on [day] in intake-time order (including off-days for
  /// every-other-day courses).
  List<Med> activeOn(DateTime day) =>
      meds.where((m) => m.isActiveOn(day)).toList()..sort(_byTimeThenName);

  /// Courses due on [day] in intake-time order.
  List<Med> scheduledOn(DateTime day) =>
      meds.where((m) => m.scheduledOn(day)).toList()..sort(_byTimeThenName);

  void clear() => meds.clear();

  Map<String, dynamic> json() => {
    'meds': [for (final med in meds) med.toJson()],
  };

  /// Strict restore. A null value keeps the diary empty (older journals).
  void restore(Object? input) {
    if (input == null) return;
    if (input is! Map ||
        input.length != 1 ||
        !input.containsKey('meds') ||
        input['meds'] is! List) {
      throw const FormatException('meds');
    }
    final raw = input['meds'] as List;
    if (raw.length > maxMeds) throw const FormatException('meds');
    final parsed = <Med>[];
    final ids = <String>{};
    final names = <String>{};
    for (final item in raw) {
      final med = Med.fromJson(item);
      if (!ids.add(med.id)) throw const FormatException('meds');
      if (!names.add(med.name.toLowerCase())) {
        throw const FormatException('meds');
      }
      parsed.add(med);
    }
    meds
      ..clear()
      ..addAll(parsed);
  }
}
