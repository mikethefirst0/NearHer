import 'cycle.dart';

/// Limits shared by the model, the form and the data centre.
const maxVisits = 100;
const maxVisitDoctorLength = 80;
const maxVisitClinicLength = 80;
const maxVisitReasonLength = 160;
const maxVisitOutcomeLength = 600;

final _visitId = RegExp(r'^[A-Za-z0-9_-]{1,32}$');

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

String _cleanDay(String value, String field) {
  final clean = value.trim();
  date(clean);
  return clean;
}

bool isValidVisitDate(String value) {
  try {
    date(value);
    return true;
  } on FormatException {
    return false;
  }
}

/// One saved doctor visit: when it happened, with whom and what came out of it.
class VisitRecord {
  factory VisitRecord({
    required String id,
    required String day,
    required String doctor,
    String clinic = '',
    String reason = '',
    String outcome = '',
    String? nextOn,
  }) {
    if (!_visitId.hasMatch(id)) throw const FormatException('id');
    final cleanDay = _cleanDay(day, 'day');
    final cleanDoctor = _cleanText(
      doctor,
      'doctor',
      maxVisitDoctorLength,
      required: true,
    );
    final cleanClinic = _cleanText(clinic, 'clinic', maxVisitClinicLength);
    final cleanReason = _cleanText(reason, 'reason', maxVisitReasonLength);
    final cleanOutcome = _cleanText(
      outcome,
      'outcome',
      maxVisitOutcomeLength,
      allowNewlines: true,
    );
    final rawNext = nextOn?.trim();
    final String? cleanNext = rawNext == null || rawNext.isEmpty
        ? null
        : _cleanDay(rawNext, 'nextOn');
    if (cleanNext != null && date(cleanNext).isBefore(date(cleanDay))) {
      throw const FormatException('nextOn');
    }
    return VisitRecord._(
      id: id,
      day: cleanDay,
      doctor: cleanDoctor,
      clinic: cleanClinic,
      reason: cleanReason,
      outcome: cleanOutcome,
      nextOn: cleanNext,
    );
  }

  VisitRecord._({
    required this.id,
    required this.day,
    required this.doctor,
    required this.clinic,
    required this.reason,
    required this.outcome,
    required this.nextOn,
  });

  final String id;
  final String day;
  final String doctor;
  final String clinic;
  final String reason;
  final String outcome;
  final String? nextOn;

  DateTime get when => date(day);
  DateTime? get next => nextOn == null ? null : date(nextOn!);

  Map<String, dynamic> toJson() => {
    'id': id,
    'day': day,
    'doctor': doctor,
    'clinic': clinic,
    'reason': reason,
    'outcome': outcome,
    'nextOn': nextOn,
  };

  factory VisitRecord.fromJson(Object? input) {
    if (input is! Map) throw const FormatException('visit');
    const keys = {
      'id',
      'day',
      'doctor',
      'clinic',
      'reason',
      'outcome',
      'nextOn',
    };
    if (input.length != keys.length || !input.keys.every(keys.contains)) {
      throw const FormatException('visit');
    }
    final id = input['id'];
    final day = input['day'];
    final doctor = input['doctor'];
    final clinic = input['clinic'];
    final reason = input['reason'];
    final outcome = input['outcome'];
    final nextOn = input['nextOn'];
    if (id is! String ||
        day is! String ||
        doctor is! String ||
        clinic is! String ||
        reason is! String ||
        outcome is! String ||
        (nextOn != null && nextOn is! String)) {
      throw const FormatException('visit');
    }
    return VisitRecord(
      id: id,
      day: day,
      doctor: doctor,
      clinic: clinic,
      reason: reason,
      outcome: outcome,
      nextOn: nextOn as String?,
    );
  }
}

int _byDayThenDoctor(VisitRecord a, VisitRecord b) {
  final byDay = b.day.compareTo(a.day);
  if (byDay != 0) return byDay;
  final byDoctor = a.doctor.toLowerCase().compareTo(b.doctor.toLowerCase());
  if (byDoctor != 0) return byDoctor;
  return a.id.compareTo(b.id);
}

/// All saved doctor visits. Kept in the local journal only.
class VisitLogData {
  final List<VisitRecord> records = [];

  VisitRecord? byId(String id) {
    for (final record in records) {
      if (record.id == id) return record;
    }
    return null;
  }

  bool add(VisitRecord record) {
    if (records.length >= maxVisits) return false;
    if (byId(record.id) != null) return false;
    records.add(record);
    return true;
  }

  bool update(VisitRecord record) {
    final index = records.indexWhere((r) => r.id == record.id);
    if (index < 0) return false;
    records[index] = record;
    return true;
  }

  /// Removes a visit and returns it with its position for undo.
  ({VisitRecord record, int index})? remove(String id) {
    final index = records.indexWhere((r) => r.id == id);
    if (index < 0) return null;
    return (record: records.removeAt(index), index: index);
  }

  bool restoreRecord(VisitRecord record, {int? index}) {
    if (records.length >= maxVisits) return false;
    if (byId(record.id) != null) return false;
    final at = index == null
        ? records.length
        : index < 0
        ? 0
        : index > records.length
        ? records.length
        : index;
    records.insert(at, record);
    return true;
  }

  /// Newest visits first; same-day visits are ordered by doctor and id.
  List<VisitRecord> ordered() =>
      List<VisitRecord>.from(records)..sort(_byDayThenDoctor);

  /// Nearest planned follow-up on or after [today], if any.
  VisitRecord? nextVisitOn(DateTime today) {
    final limit = civil(today);
    VisitRecord? best;
    for (final record in records) {
      final next = record.nextOn;
      if (next == null) continue;
      if (date(next).isBefore(limit)) continue;
      if (best == null) {
        best = record;
        continue;
      }
      final byNext = next.compareTo(best.nextOn!);
      if (byNext < 0 ||
          (byNext == 0 &&
              record.doctor.toLowerCase().compareTo(best.doctor.toLowerCase()) <
                  0)) {
        best = record;
      }
    }
    return best;
  }

  void clear() => records.clear();

  Map<String, dynamic> json() => {
    'visits': [for (final record in records) record.toJson()],
  };

  /// Strict: invalid data throws [FormatException], so backups stay exact.
  /// In lenient mode the caller's step() keeps a good-enough default.
  void restore(Object? input) {
    if (input == null) return;
    if (input is! Map ||
        input.length != 1 ||
        !input.containsKey('visits') ||
        input['visits'] is! List) {
      throw const FormatException('visits');
    }
    final list = input['visits'] as List;
    if (list.length > maxVisits) throw const FormatException('visits');
    final parsed = <VisitRecord>[];
    final ids = <String>{};
    for (final raw in list) {
      final record = VisitRecord.fromJson(raw);
      if (!ids.add(record.id)) throw const FormatException('visit id');
      parsed.add(record);
    }
    records
      ..clear()
      ..addAll(parsed);
  }
}
