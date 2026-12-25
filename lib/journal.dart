import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'cycle.dart';
import 'snapshot.dart';

class Journal {
  final Set<String> days = {}, excluded = {}, habits = {};
  final Map<String, String> feelings = {};
  final Map<String, Map<String, dynamic>> entries = {};
  final Map<String, String> routines = {
    for (final h in ['Выпить воды', 'Размяться', 'Сделать паузу']) h: h,
  };
  final Set<String> practice = {}, chapters = {}, requests = {};
  final Map<String, String> dates = {};
  final Map<String, String> partnerDates = {};
  final Set<String> packed = {}, hiddenNotes = {}, disabledFields = {};
  final List<String> notes = [];
  bool guidance = true;
  String? profile;
  int periodHint = 5;
  bool discreet = false;
  bool deviceLock = false;
  String? requestDay;
  bool saveRoutine(String value, {String? id}) {
    final name = value.trim();
    if (name.isEmpty ||
        name.length > 48 ||
        (id == null && routines.length >= 5) ||
        routines.entries.any(
          (e) => e.key != id && e.value.toLowerCase() == name.toLowerCase(),
        )) {
      return false;
    }
    var next = DateTime.now().microsecondsSinceEpoch;
    while (routines.containsKey('$next') ||
        habits.any((h) => h.endsWith(':$next'))) {
      next++;
    }
    routines[id ?? '$next'] = name;
    return true;
  }

  void record(String day, Map<String, dynamic> values) {
    date(day);
    final minutes = values['sleepMinutes'];
    if (minutes != null && (minutes is! int || minutes < 0 || minutes > 1440)) {
      throw const FormatException('sleepMinutes');
    }
    final tags = values['tags'];
    if (tags != null &&
        (tags is! List ||
            tags.length > 8 ||
            tags.any(
              (e) =>
                  e is! String ||
                  e.trim().isEmpty ||
                  e.length > 32 ||
                  e.trim() != e,
            ) ||
            tags.map((e) => e.toString().toLowerCase()).toSet().length !=
                tags.length)) {
      throw const FormatException('tags');
    }
    if (values.isEmpty) {
      entries.remove(day);
    } else {
      entries[day] = Map.of(values);
    }
  }

  bool? partner;
  bool paused = false, demo = false;
  String? received;
  String theme = 'Система';
  int fallback = 28, limit = 6;
  Rhythm rhythm(DateTime today) => Rhythm(
    days,
    today,
    excluded: excluded,
    paused: paused,
    fallback: fallback,
    periodHint: periodHint,
    limit: limit,
  );
  Map<String, dynamic> json() => {
    'version': 1,
    'days': days.toList(),
    'excluded': excluded.toList(),
    'habits': habits.toList(),
    'feelings': feelings,
    'entries': entries,
    'routines': routines,
    'practice': practice.toList(),
    'chapters': chapters.toList(),
    'requests': requests.toList(),
    'requestDay': requestDay,
    'dates': dates,
    'partnerDates': partnerDates,
    'packed': packed.toList(),
    'notes': notes,
    'hiddenNotes': hiddenNotes.toList(),
    'disabledFields': disabledFields.toList(),
    'guidance': guidance,
    'profile': profile,
    'periodHint': periodHint,
    'discreet': discreet,
    'deviceLock': deviceLock,
    'partner': partner,
    'paused': paused,
    'demo': demo,
    'received': received,
    'theme': theme,
    'fallback': fallback,
    'limit': limit,
  };
  Journal();
  Journal.read(String value) {
    final m = jsonDecode(value);
    if (m['version'] != 1) throw const FormatException();
    days.addAll(List<String>.from(m['days']));
    excluded.addAll(List<String>.from(m['excluded']));
    for (final d in [...days, ...excluded]) {
      date(d);
    }
    habits.addAll(List<String>.from(m['habits']));
    feelings.addAll(Map<String, String>.from(m['feelings']));
    if (m['routines'] != null) {
      routines
        ..clear()
        ..addAll(Map<String, String>.from(m['routines']));
    }
    for (final e in Map<String, dynamic>.from(m['entries'] ?? {}).entries) {
      record(e.key, Map<String, dynamic>.from(e.value));
    }
    dates.addAll(Map<String, String>.from(m['dates'] ?? {}));
    partnerDates.addAll(Map<String, String>.from(m['partnerDates'] ?? {}));
    packed.addAll(List<String>.from(m['packed'] ?? []));
    notes.addAll(List<String>.from(m['notes'] ?? []));
    hiddenNotes.addAll(List<String>.from(m['hiddenNotes'] ?? []));
    disabledFields.addAll(List<String>.from(m['disabledFields'] ?? []));
    guidance = m['guidance'] ?? true;
    profile = m['profile'];
    periodHint = m['periodHint'] ?? 5;
    practice.addAll(List<String>.from(m['practice'] ?? []));
    chapters.addAll(List<String>.from(m['chapters'] ?? []));
    requests.addAll(
      List<String>.from(m['requests'] ?? []).where(care.containsKey),
    );
    discreet = m['discreet'] ?? false;
    deviceLock = m['deviceLock'] ?? false;
    requestDay = m['requestDay'];
    partner = m['partner'];
    paused = m['paused'];
    demo = m['demo'];
    theme = m['theme'];
    fallback = m['fallback'];
    limit = m['limit'];
    received = m['received'];
    if (received != null) Snapshot.parse(received!);
  }
  void example(DateTime today) {
    if (days.isNotEmpty ||
        feelings.isNotEmpty ||
        habits.isNotEmpty ||
        received != null) {
      return;
    }
    demo = true;
    for (int i = 0; i < 7; i++) {
      final d = iso(today.subtract(Duration(days: i)));
      entries[d] = {
        'pain': [1, 2, 1, 3, 2, 1, 2][i],
        'mood': [4, 3, 5, 3, 4, 4, 3][i],
        'temperature': [36.6, 36.5, 36.7, 36.3, 36.4, 36.2, 36.4][i],
      };
    }
    for (final n in [17, 46, 74, 104, 132]) {
      for (var i = 0; i < 5; i++) {
        days.add(iso(today.subtract(Duration(days: n - i))));
      }
    }
  }
}

class LocalStore {
  static const key = 'nearher.sandbox.v1';
  final prefs = SharedPreferencesAsync();
  Future<Journal> load() async {
    final s = await prefs.getString(key);
    return s == null ? Journal() : Journal.read(s);
  }

  Future<void> save(Journal j) => prefs.setString(key, jsonEncode(j.json()));
}
