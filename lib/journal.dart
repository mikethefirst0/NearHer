import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'cycle.dart';
import 'snapshot.dart';
import 'support_data.dart';
import 'care_collection.dart';
import 'ferritin.dart';
import 'meds.dart';
import 'visit_prep.dart';
import 'visits.dart';

class Journal {
  final Set<String> days = {}, excluded = {}, habits = {};
  final List<PauseRange> pauseRanges = [];
  final Map<String, String> feelings = {};
  final Map<String, Map<String, dynamic>> entries = {};
  static const defaultRoutines = ['Выпить воды', 'Размяться', 'Сделать паузу'];
  final Map<String, String> routines = {for (final h in defaultRoutines) h: h};
  final Set<String> practice = {}, chapters = {}, requests = {};
  final ownerCollection = CareCollection(),
      partnerCollection = CareCollection();
  final ferritin = FerritinData();
  final visitPrep = VisitPrepData();
  final meds = MedData();
  final visits = VisitLogData();
  CareCollection get collection =>
      partner == true ? partnerCollection : ownerCollection;
  int get partnerCredit =>
      practice
          .where((s) => RegExp(r'^\d{4}-\d{2}-\d{2}:[0-3]$').hasMatch(s))
          .map((s) => s.split(':').first)
          .toSet()
          .length +
      chapters.where(const {'0', '1', '2', '3'}.contains).length;
  int get careCredit => partner == true ? partnerCredit : 0;
  void updateCare(void Function() edit) {
    collection.credit(careCredit);
    edit();
    collection.credit(careCredit);
  }

  final Map<String, String> dates = {};
  final Map<String, String> partnerDates = {};
  final Set<String> packed = {}, hiddenNotes = {}, disabledFields = {};
  final List<String> notes = [];
  bool guidance = true;
  bool ownerIdeas = true, partnerIdeas = true, warmNotes = true;
  final Set<String> hiddenIdeas = {};
  String? profile;
  int periodHint = 5;
  bool discreet = false;
  bool advanced = false;
  bool reduceMotion = false;
  bool haptics = true;
  bool showPairTab = true;
  bool personalOnly = false;
  bool get pairTabVisible => showPairTab && !personalOnly;
  bool deviceLock = false;
  bool appPin = false;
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
    final signs = values['pms'];
    if (signs != null &&
        (signs is! List ||
            signs.isEmpty ||
            signs.length > pmsSigns.length ||
            signs.toSet().length != signs.length ||
            !signs.every(pmsSigns.containsKey))) {
      throw const FormatException('pms');
    }
    if (values.containsKey('flow') && !flowNames.containsKey(values['flow'])) {
      throw const FormatException('flow');
    }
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

  bool addPauseRange(PauseRange range) {
    if (pauseRanges.length >= maxPauseRanges ||
        pauseRanges.any((existing) => existing.overlaps(range))) {
      return false;
    }
    pauseRanges.add(range);
    pauseRanges.sort((a, b) => a.start.compareTo(b.start));
    return true;
  }

  bool? partner;
  bool paused = false, demo = false;
  bool autoLengths = true;
  bool estimateFertileWindow = false;
  String lifeStage = 'unspecified';
  String? received;
  static const materialYou = 'Material You';
  static const themes = [
    'Система',
    'Роза',
    'Океан',
    'Тёмная',
    'AMOLED',
    materialYou,
  ];
  String theme = themes.first;
  String language = 'system';

  /// Day the last backup file was handed to the share sheet on this device.
  String? lastBackup;
  int fallback = 28, limit = 6;
  Rhythm rhythm(DateTime today) => Rhythm(
    days,
    today,
    excluded: excluded,
    paused: paused,
    automatic: autoLengths,
    fallback: fallback,
    periodHint: periodHint,
    limit: limit,
    pauses: pauseRanges,
  );
  Map<String, dynamic> json() => {
    'version': 1,
    'days': days.toList(),
    'excluded': excluded.toList(),
    'pauseRanges': [for (final range in pauseRanges) range.toJson()],
    'habits': habits.toList(),
    'feelings': feelings,
    'entries': entries,
    'routines': routines,
    'practice': practice.toList(),
    'ownerCollection': ownerCollection.json(),
    'partnerCollection': partnerCollection.json(),
    'ferritin': ferritin.json(),
    'visitPrep': visitPrep.json(),
    'meds': meds.json(),
    'visits': visits.json(),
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
    'ownerIdeas': ownerIdeas,
    'partnerIdeas': partnerIdeas,
    'warmNotes': warmNotes,
    'hiddenIdeas': hiddenIdeas.toList(),
    'profile': profile,
    'periodHint': periodHint,
    'discreet': discreet,
    'advanced': advanced,
    'reduceMotion': reduceMotion,
    'haptics': haptics,
    'showPairTab': showPairTab,
    'personalOnly': personalOnly,
    'deviceLock': deviceLock,
    'appPin': appPin,
    'partner': partner,
    'paused': paused,
    'autoLengths': autoLengths,
    'estimateFertileWindow': estimateFertileWindow,
    'lifeStage': lifeStage,
    'demo': demo,
    'received': received,
    'theme': theme,
    'language': language,
    'lastBackup': ?lastBackup,
    'fallback': fallback,
    'limit': limit,
  };

  /// Days a lenient read could not parse; never stored.
  final List<String> skipped = [];
  Journal();

  /// Strict by default: backups and pair data must be exact. Lenient mode only
  /// opens the local diary after damage or an update: a broken field keeps
  /// its default and a broken day is skipped.
  Journal.read(String value, {bool lenient = false}) {
    final m = jsonDecode(value);
    if (m['version'] != 1) throw const FormatException();
    void step(void Function() read) {
      if (!lenient) return read();
      try {
        read();
      } catch (_) {}
    }

    if (lenient) {
      for (final (name, target) in [('days', days), ('excluded', excluded)]) {
        for (final d in m[name] is List ? m[name] as List : const []) {
          step(() {
            date(d);
            target.add(d);
          });
        }
      }
    } else {
      days.addAll(List<String>.from(m['days']));
      excluded.addAll(List<String>.from(m['excluded']));
      for (final d in [...days, ...excluded]) {
        date(d);
      }
    }
    step(() {
      final raw = m['pauseRanges'];
      if (raw == null) return;
      if (raw is! List || raw.length > maxPauseRanges) {
        throw const FormatException('pauseRanges');
      }
      final parsed = [for (final item in raw) PauseRange.fromJson(item)]
        ..sort((a, b) => a.start.compareTo(b.start));
      for (var i = 1; i < parsed.length; i++) {
        if (parsed[i - 1].overlaps(parsed[i])) {
          throw const FormatException('pauseRanges');
        }
      }
      pauseRanges
        ..clear()
        ..addAll(parsed);
    });
    step(() => habits.addAll(List<String>.from(m['habits'])));
    step(() => feelings.addAll(Map<String, String>.from(m['feelings'])));
    step(() {
      if (m['routines'] == null) return;
      final names = Map<String, String>.from(m['routines']);
      routines
        ..clear()
        ..addAll(names);
    });
    step(() {
      for (final e in Map<String, dynamic>.from(m['entries'] ?? {}).entries) {
        if (!lenient) {
          record(e.key, Map<String, dynamic>.from(e.value));
          continue;
        }
        try {
          record(e.key, Map<String, dynamic>.from(e.value));
        } catch (_) {
          skipped.add(e.key);
        }
      }
    });
    step(() => dates.addAll(Map<String, String>.from(m['dates'] ?? {})));
    step(
      () => partnerDates.addAll(
        Map<String, String>.from(m['partnerDates'] ?? {}),
      ),
    );
    step(() => packed.addAll(List<String>.from(m['packed'] ?? [])));
    step(() => notes.addAll(cleanNotes(m['notes'])));
    step(() => hiddenIdeas.addAll(knownHidden(m['hiddenIdeas'])));
    ownerIdeas = m['ownerIdeas'] != false;
    partnerIdeas = m['partnerIdeas'] != false;
    warmNotes = m['warmNotes'] != false;
    step(() => hiddenNotes.addAll(List<String>.from(m['hiddenNotes'] ?? [])));
    step(
      () => disabledFields.addAll(List<String>.from(m['disabledFields'] ?? [])),
    );
    step(() => guidance = m['guidance'] ?? true);
    step(() => profile = m['profile']);
    step(() => periodHint = m['periodHint'] ?? 5);
    step(() => practice.addAll(List<String>.from(m['practice'] ?? [])));
    step(() => chapters.addAll(List<String>.from(m['chapters'] ?? [])));
    step(() => ownerCollection.restore(m['ownerCollection']));
    step(() => partnerCollection.restore(m['partnerCollection']));
    step(() => ferritin.restore(m['ferritin']));
    step(() => visitPrep.restore(m['visitPrep']));
    step(() => meds.restore(m['meds']));
    step(() => visits.restore(m['visits']));
    partnerCollection.credit(partnerCredit);
    step(
      () => requests.addAll(
        List<String>.from(m['requests'] ?? []).where(care.containsKey),
      ),
    );
    step(() => discreet = m['discreet'] ?? false);
    advanced = m['advanced'] == true;
    reduceMotion = m['reduceMotion'] == true;
    haptics = m['haptics'] != false;
    showPairTab = m['showPairTab'] != false;
    step(() => deviceLock = m['deviceLock'] ?? false);
    step(() {
      final value = m['appPin'];
      if (value != null && value is! bool) {
        throw const FormatException('appPin');
      }
      appPin = value ?? false;
    });
    step(() => requestDay = m['requestDay']);
    step(() => partner = m['partner']);
    personalOnly = partner == false && m['personalOnly'] == true;
    step(() => paused = m['paused']);
    autoLengths = m['autoLengths'] != false;
    estimateFertileWindow = m['estimateFertileWindow'] == true;
    lifeStage = lifeStages.containsKey(m['lifeStage'])
        ? m['lifeStage'] as String
        : 'unspecified';
    step(() => demo = m['demo']);
    step(() => theme = m['theme']);
    language = const {'ru', 'en'}.contains(m['language'])
        ? m['language'] as String
        : 'system';
    step(() {
      final day = m['lastBackup'] as String?;
      if (day != null) date(day);
      lastBackup = day;
    });
    step(() => fallback = m['fallback']);
    step(() => limit = m['limit']);
    step(() {
      final data = m['received'] as String?;
      if (data != null) Snapshot.parse(data);
      received = data;
    });
    if (!lenient) return;
    if (!themes.contains(theme)) theme = themes.first;
    if (fallback < 21 || fallback > 45) fallback = 28;
    if (limit < 2 || limit > 13) limit = 6;
    if (periodHint < 2 || periodHint > 10) periodHint = 5;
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

enum LoadSource { fresh, primary, repaired, spare }

class LocalStore {
  static const key = 'nearher.sandbox.v1';
  static const spare = 'nearher.sandbox.v1.bak';
  final prefs = SharedPreferencesAsync();
  bool _kept = false;

  /// Opens the diary as is; then leniently; then from the last good copy.
  Future<(Journal, LoadSource)> open() async {
    final s = await prefs.getString(key);
    if (s == null) return (Journal(), LoadSource.fresh);
    try {
      return (Journal.read(s), LoadSource.primary);
    } catch (_) {}
    try {
      return (Journal.read(s, lenient: true), LoadSource.repaired);
    } catch (_) {}
    final copy = await prefs.getString(spare);
    for (final lenient in [false, true]) {
      try {
        return (Journal.read(copy!, lenient: lenient), LoadSource.spare);
      } catch (_) {}
    }
    throw const FormatException();
  }

  Future<Journal> load() async => (await open()).$1;
  Future<String?> raw() => prefs.getString(key);

  /// Once per launch the previous good diary is kept aside before the first
  /// overwrite, so a bad write or update never leaves the user with nothing.
  Future<void> save(Journal j) async {
    if (!_kept) {
      _kept = true;
      final before = await prefs.getString(key);
      if (before != null) {
        try {
          Journal.read(before);
          await prefs.setString(spare, before);
        } catch (_) {}
      }
    }
    await prefs.setString(key, jsonEncode(j.json()));
  }
}
