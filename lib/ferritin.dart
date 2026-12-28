import 'cycle.dart';
import 'cycle.dart' as cycle;

/// Ferritin is the body's iron store, measured in ng/mL (same as µg/L).
/// The zones below are orientation only: laboratories and assays differ.
enum FerritinZone { veryLow, low, borderline, comfortable, high }

const ferritinZoneLabels = {
  FerritinZone.veryLow: 'Очень низкий — вероятен дефицит',
  FerritinZone.low: 'Низкий запас',
  FerritinZone.borderline: 'Пограничный — симптомы ещё возможны',
  FerritinZone.comfortable: 'Обычно комфортный диапазон',
  FerritinZone.high: 'Высокий — обсудите с врачом',
};

FerritinZone ferritinZone(double value) {
  if (value < 15) return FerritinZone.veryLow;
  if (value < 30) return FerritinZone.low;
  if (value < 50) return FerritinZone.borderline;
  if (value <= 150) return FerritinZone.comfortable;
  return FerritinZone.high;
}

const ferritinSymptomLabels = {
  'fatigue': 'Усталость',
  'breathless': 'Одышка при нагрузке',
  'hairLoss': 'Выпадение волос',
  'nails': 'Ломкость ногтей',
  'cold': 'Холодные руки и ноги',
  'restlessLegs': 'Синдром беспокойных ног',
  'pica': 'Тяга к льду или крахмалу',
  'dizziness': 'Головокружение',
  'pallor': 'Бледность',
};

const ferritinModeLabels = {
  'pregnancy': 'Беременность / планирование',
  'vegetarian': 'Вегетарианство',
  'donor': 'Донорство крови',
  'sport': 'Интенсивный спорт',
};

enum FerritinFlag {
  lowWithSymptoms,
  lowHemoglobin,
  fainting,
  palpitations,
  blackStool,
  pregnancy,
}

const ferritinFlagLabels = {
  FerritinFlag.lowWithSymptoms: 'Ферритин ниже 15 нг/мл при симптомах',
  FerritinFlag.lowHemoglobin: 'Гемоглобин ниже 120 г/л',
  FerritinFlag.fainting: 'Был обморок',
  FerritinFlag.palpitations: 'Учащённое сердцебиение в покое',
  FerritinFlag.blackStool: 'Чёрный стул',
  FerritinFlag.pregnancy:
      'Беременность или планирование — контроль по назначению врача',
};

String? _optionalText(Object? value, int max) {
  if (value == null) return null;
  if (value is! String || value.length > max) throw const FormatException();
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

double _requiredNum(Object? value, num min, num max) {
  if (value is! num || !value.isFinite) throw const FormatException();
  final v = value.toDouble();
  if (v < min || v > max) throw const FormatException();
  return v;
}

class FerritinReading {
  const FerritinReading({
    required this.date,
    required this.value,
    this.hemoglobin,
    this.crp,
    this.note,
    this.lab,
  });

  final String date;
  final double value;
  final double? hemoglobin;
  final double? crp;
  final String? note;
  final String? lab;

  FerritinZone get zone => ferritinZone(value);

  Map<String, dynamic> json() => {
    'date': date,
    'value': value,
    'hemoglobin': ?hemoglobin,
    'crp': ?crp,
    'note': ?note,
    'lab': ?lab,
  };

  factory FerritinReading.parse(Object? raw) {
    if (raw is! Map) throw const FormatException();
    final day = raw['date'];
    if (day is! String) throw const FormatException();
    cycle.date(day);
    final value = _requiredNum(raw['value'], 0, 5000);
    final hb = raw['hemoglobin'] == null
        ? null
        : _requiredNum(raw['hemoglobin'], 30, 250);
    final crp = raw['crp'] == null ? null : _requiredNum(raw['crp'], 0, 500);
    return FerritinReading(
      date: day,
      value: value,
      hemoglobin: hb,
      crp: crp,
      note: _optionalText(raw['note'], 300),
      lab: _optionalText(raw['lab'], 80),
    );
  }
}

class SymptomCheck {
  const SymptomCheck({
    this.scores = const {},
    this.fainting = false,
    this.palpitations = false,
    this.blackStool = false,
  });

  final Map<String, int> scores;
  final bool fainting, palpitations, blackStool;

  bool get isEmpty =>
      scores.values.every((v) => v == 0) &&
      !fainting &&
      !palpitations &&
      !blackStool;

  bool get hasSymptomScores => scores.values.any((v) => v > 0);

  bool get hasSymptoms => !isEmpty;

  int get total => scores.values.fold(0, (a, b) => a + b);

  Map<String, dynamic> json() => {
    'scores': {
      for (final e in scores.entries)
        if (e.value > 0) e.key: e.value,
    },
    'fainting': fainting,
    'palpitations': palpitations,
    'blackStool': blackStool,
  };

  factory SymptomCheck.parse(Object? raw) {
    if (raw is! Map) throw const FormatException();
    final scores = <String, int>{};
    final input = raw['scores'] ?? const {};
    if (input is! Map) throw const FormatException();
    for (final e in input.entries) {
      if (!ferritinSymptomLabels.containsKey(e.key)) {
        throw const FormatException();
      }
      final v = e.value;
      if (v is! int || v < 0 || v > 3) throw const FormatException();
      if (v > 0) scores[e.key as String] = v;
    }
    bool flag(String key) {
      final v = raw[key];
      if (v == null) return false;
      if (v is! bool) throw const FormatException();
      return v;
    }

    return SymptomCheck(
      scores: scores,
      fainting: flag('fainting'),
      palpitations: flag('palpitations'),
      blackStool: flag('blackStool'),
    );
  }
}

const ferritinSchedules = {
  'daily': 'Ежедневно',
  'every_other_day': 'Через день',
};

final _timeOfDay = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

class FerritinSupplement {
  const FerritinSupplement({
    required this.id,
    required this.drug,
    required this.doseMg,
    required this.schedule,
    required this.time,
    required this.reminder,
    required this.startedOn,
  });

  final String id, drug, schedule, time, startedOn;
  final double doseMg;
  final bool reminder;

  Map<String, dynamic> json() => {
    'id': id,
    'drug': drug,
    'doseMg': doseMg,
    'schedule': schedule,
    'time': time,
    'reminder': reminder,
    'startedOn': startedOn,
  };

  factory FerritinSupplement.parse(Object? raw) {
    if (raw is! Map) throw const FormatException();
    final id = raw['id'];
    final drug = raw['drug'];
    final schedule = raw['schedule'];
    final time = raw['time'];
    final startedOn = raw['startedOn'];
    final reminder = raw['reminder'];
    if (id is! String || id.isEmpty || id.length > 40) {
      throw const FormatException();
    }
    if (drug is! String) throw const FormatException();
    final name = drug.trim();
    if (name.isEmpty || name.length > 60 || name != drug) {
      throw const FormatException();
    }
    if (schedule is! String || !ferritinSchedules.containsKey(schedule)) {
      throw const FormatException();
    }
    if (time is! String || !_timeOfDay.hasMatch(time)) {
      throw const FormatException();
    }
    if (startedOn is! String) throw const FormatException();
    date(startedOn);
    if (reminder is! bool) throw const FormatException();
    return FerritinSupplement(
      id: id,
      drug: name,
      doseMg: _requiredNum(raw['doseMg'], 1, 400),
      schedule: schedule,
      time: time,
      reminder: reminder,
      startedOn: startedOn,
    );
  }
}

class BleedingSignals {
  const BleedingSignals({
    this.longPeriods = 0,
    this.heavyFlowDays = 0,
    this.clots = false,
    this.frequentChange = false,
  });

  final int longPeriods, heavyFlowDays;
  final bool clots, frequentChange;

  List<String> get reasons => [
    if (longPeriods > 0) 'Менструация длится дольше 7 дней',
    if (heavyFlowDays > 0) 'Отмечены обильные дни менструации',
    if (clots) 'Сгустки при менструации',
    if (frequentChange) 'Смена средства чаще чем раз в 2 часа',
  ];

  bool get risk => reasons.isNotEmpty;
}

class FerritinData {
  static const int minFollowUpWeeks = 8, maxFollowUpWeeks = 12;
  static const int defaultFollowUpWeeks = 10;

  final List<FerritinReading> readings = [];
  final List<FerritinSupplement> supplements = [];
  final Map<String, SymptomCheck> checks = {};
  final Set<String> modes = {};
  final Set<String> readCards = {}, usefulCards = {};
  bool clots = false, frequentChange = false, partnerShare = false;
  int followUpWeeks = defaultFollowUpWeeks;

  /// Newest first.
  FerritinReading? get latestReading =>
      readings.isEmpty ? null : readings.first;
  List<FerritinReading> get ascending => readings.reversed.toList();
  FerritinReading? get latestHemoglobinReading {
    for (final r in readings) {
      if (r.hemoglobin != null) return r;
    }
    return null;
  }

  SymptomCheck? get latestCheck {
    if (checks.isEmpty) return null;
    String? latest;
    for (final day in checks.keys) {
      if (latest == null || day.compareTo(latest) > 0) latest = day;
    }
    return checks[latest];
  }

  /// Positive means the store is growing.
  double? get trend {
    if (readings.length < 2) return null;
    return readings[0].value - readings[1].value;
  }

  bool get crpElevated {
    final crp = latestReading?.crp;
    return crp != null && crp > 5;
  }

  void addReading(FerritinReading reading) {
    readings.removeWhere((r) => r.date == reading.date);
    readings.add(reading);
    readings.sort((a, b) => b.date.compareTo(a.date));
  }

  bool addSupplement(FerritinSupplement supplement) {
    if (supplements.length >= 20 ||
        supplements.any((s) => s.id == supplement.id)) {
      return false;
    }
    supplements.add(supplement);
    return true;
  }

  void removeSupplement(String id) =>
      supplements.removeWhere((s) => s.id == id);

  /// Clears all ferritin data for an undo snapshot restore.
  void clear() {
    readings.clear();
    supplements.clear();
    checks.clear();
    modes.clear();
    readCards.clear();
    usefulCards.clear();
    clots = false;
    frequentChange = false;
    partnerShare = false;
    followUpWeeks = defaultFollowUpWeeks;
  }

  void setCheck(String day, SymptomCheck check) {
    date(day);
    if (check.isEmpty) {
      checks.remove(day);
    } else {
      checks[day] = check;
    }
  }

  DateTime? controlDate() {
    if (supplements.isEmpty) return null;
    DateTime? start;
    for (final s in supplements) {
      final d = date(s.startedOn);
      if (start == null || d.isBefore(start)) start = d;
    }
    final weeks = followUpWeeks.clamp(minFollowUpWeeks, maxFollowUpWeeks);
    var next = start!.add(Duration(days: weeks * 7));
    final latest = latestReading;
    if (latest != null) {
      final d = date(latest.date);
      if (!d.isBefore(next)) next = d.add(Duration(days: weeks * 7));
    }
    return next;
  }

  int? daysToControl(DateTime today) =>
      controlDate()?.difference(civil(today)).inDays;

  List<FerritinFlag> redFlags() {
    final flags = <FerritinFlag>[];
    final latest = latestReading;
    final check = latestCheck;
    if (latest != null && latest.value < 15 && (check?.hasSymptoms ?? false)) {
      flags.add(FerritinFlag.lowWithSymptoms);
    }
    final hb = latestHemoglobinReading?.hemoglobin;
    if (hb != null && hb < 120) flags.add(FerritinFlag.lowHemoglobin);
    if (check?.fainting ?? false) flags.add(FerritinFlag.fainting);
    if (check?.palpitations ?? false) flags.add(FerritinFlag.palpitations);
    if (check?.blackStool ?? false) flags.add(FerritinFlag.blackStool);
    if (modes.contains('pregnancy')) flags.add(FerritinFlag.pregnancy);
    return flags;
  }

  /// Partner sees only the zone and reminder state, never measured values.
  ({FerritinZone? zone, String reminder}) partnerInfo(DateTime today) {
    final latest = latestReading;
    final days = daysToControl(today);
    return (
      zone: latest == null ? null : ferritinZone(latest.value),
      reminder: days == null
          ? 'none'
          : days <= 0
          ? 'due'
          : days <= 14
          ? 'soon'
          : 'planned',
    );
  }

  Map<String, dynamic> json() => {
    'readings': readings.map((r) => r.json()).toList(),
    'supplements': supplements.map((s) => s.json()).toList(),
    'checks': {for (final e in checks.entries) e.key: e.value.json()},
    'modes': modes.toList(),
    'clots': clots,
    'frequentChange': frequentChange,
    'readCards': readCards.toList(),
    'usefulCards': usefulCards.toList(),
    'partnerShare': partnerShare,
    'followUpWeeks': followUpWeeks,
  };

  /// Strict: invalid data throws [FormatException], so backups stay exact.
  /// In lenient mode the caller's step() keeps a good-enough default.
  void restore(Object? input) {
    if (input == null) return;
    if (input is! Map) throw const FormatException();
    final list = input['readings'];
    if (list is! List || list.length > 500) throw const FormatException();
    for (final raw in list) {
      final r = FerritinReading.parse(raw);
      if (readings.any((e) => e.date == r.date)) throw const FormatException();
      readings.add(r);
    }
    readings.sort((a, b) => b.date.compareTo(a.date));

    final sup = input['supplements'];
    if (sup is! List || sup.length > 20) throw const FormatException();
    for (final raw in sup) {
      final s = FerritinSupplement.parse(raw);
      if (!addSupplement(s)) throw const FormatException();
    }

    final checkMap = input['checks'];
    if (checkMap is! Map || checkMap.length > 2000) {
      throw const FormatException();
    }
    for (final e in checkMap.entries) {
      final day = e.key;
      if (day is! String) throw const FormatException();
      date(day);
      final c = SymptomCheck.parse(e.value);
      if (!c.isEmpty) checks[day] = c;
    }

    final modeList = input['modes'];
    if (modeList is! List) throw const FormatException();
    for (final m in modeList) {
      if (m is! String || !ferritinModeLabels.containsKey(m)) {
        throw const FormatException();
      }
      modes.add(m);
    }

    bool flag(String key) {
      final v = input[key] ?? false;
      if (v is! bool) throw const FormatException();
      return v;
    }

    clots = flag('clots');
    frequentChange = flag('frequentChange');
    partnerShare = flag('partnerShare');

    final cardIds = ferritinCards.map((c) => c.id).toSet();
    for (final target in [readCards, usefulCards]) {
      final value = input[target == readCards ? 'readCards' : 'usefulCards'];
      if (value == null) continue;
      if (value is! List) throw const FormatException();
      for (final id in value) {
        if (id is! String || !cardIds.contains(id)) {
          throw const FormatException();
        }
        target.add(id);
      }
    }

    final weeks = input['followUpWeeks'] ?? defaultFollowUpWeeks;
    if (weeks is! int || weeks < minFollowUpWeeks || weeks > maxFollowUpWeeks) {
      throw const FormatException();
    }
    followUpWeeks = weeks;
  }
}

const ferritinCardCategories = {
  'basics': 'Основы',
  'tests': 'Анализы',
  'food': 'Питание',
  'supplements': 'Добавки',
  'symptoms': 'Симптомы',
  'risks': 'Риски',
  'special': 'Особые случаи',
};

const ferritinEvidenceLabels = {
  'high': 'Высокая',
  'moderate': 'Средняя',
  'limited': 'Ограниченная',
};

class FerritinCard {
  const FerritinCard(
    this.id,
    this.category,
    this.title,
    this.text,
    this.action,
    this.evidence, {
    this.modes = const {},
    this.zones = const {},
  });

  final String id, category, title, text, action, evidence;
  final Set<String> modes;
  final Set<FerritinZone> zones;
}

const ferritinCards = [
  FerritinCard(
    'storage',
    'basics',
    'Ферритин — это склад железа',
    'Ферритин показывает, сколько железа организм держит в запасе. Гемоглобин обычно снижается позже, когда запас уже заметно истощён. Поэтому нормальный гемоглобин ещё не исключает дефицита.',
    'Посмотрите свой последний ферритин и его зону на дашборде.',
    'high',
  ),
  FerritinCard(
    'morning-lab',
    'tests',
    'Сдавайте анализ утром, вне острой болезни',
    'Ферритин меняется при воспалении и после нагрузки, поэтому сравнимые условия важнее одного удачного дня. По возможности сдавайте кровь утром, не во время простуды и в одной лаборатории.',
    'Запишите лабораторию и дату последнего анализа в карточке анализа.',
    'moderate',
  ),
  FerritinCard(
    'vitamin-c',
    'food',
    'Железо и витамин C вместе',
    'Витамин C помогает усваивать негемовое железо из тарелки и добавок. Добавьте к приёму перец, цитрусовые, киви или немного квашеной капусты.',
    'Добавьте продукт с витамином C к приёму добавки или к основному блюду с железом.',
    'moderate',
    zones: {FerritinZone.veryLow, FerritinZone.low, FerritinZone.borderline},
  ),
  FerritinCard(
    'blockers',
    'supplements',
    'Чай, кофе и кальций — не вместе с таблеткой',
    'Танины чая и кофе и кальций из молочных продуктов мешают всасыванию железа. Разнесите их с приёмом добавки хотя бы на 2 часа.',
    'Проверьте время приёма добавки и уберите чай, кофе и молочное на 2 часа вокруг него.',
    'moderate',
    zones: {FerritinZone.veryLow, FerritinZone.low, FerritinZone.borderline},
  ),
  FerritinCard(
    'alternate-day',
    'supplements',
    'Через день может быть мягче',
    'При ежедневном приёме гормон гепсидин может снижать всасывание следующей дозы. Приём через день иногда усваивается не хуже и переносится легче для ЖКТ. Обсудите схему с врачом.',
    'Спросите врача, подходит ли вам схема через день, и отметьте её в списке добавок.',
    'limited',
    zones: {FerritinZone.veryLow, FerritinZone.low, FerritinZone.borderline},
  ),
  FerritinCard(
    'heme',
    'food',
    'Гемовое железо из мяса, печени и рыбы',
    'Железо из красного мяса, печени и рыбы усваивается лучше, чем из растительных продуктов. Это не значит, что печень нужна каждый день: важнее регулярность и разнообразие.',
    'Добавьте один источник гемового железа в основной приём пищи 2–3 раза в неделю.',
    'moderate',
    zones: {FerritinZone.veryLow, FerritinZone.low, FerritinZone.borderline},
  ),
  FerritinCard(
    'plant',
    'food',
    'Растительное железо: сочетания и подготовка',
    'Чечевица, нут, фасоль, тофу, тыквенные семечки и шпинат дают железо, особенно вместе с витамином C. Замачивание и проращивание бобовых снижает фитаты, которые мешают усвоению.',
    'Замочите бобовые на ночь и добавьте к блюду овощи с витамином C.',
    'limited',
    modes: {'vegetarian'},
  ),
  FerritinCard(
    'side-effects',
    'supplements',
    'Запор и тошнота: что обсудить с врачом',
    'Железо часто вызывает запор, тошноту или дискомфорт в животе. Иногда помогает приём с небольшим количеством еды или другая форма препарата. Тёмный стул от таблеток железа обычно безвреден, но чёрный дёгтеобразный стул или кровь — повод срочно обратиться к врачу.',
    'Запишите побочный эффект и его время, чтобы обсудить с врачом смену формы или дозы.',
    'moderate',
    zones: {FerritinZone.veryLow, FerritinZone.low, FerritinZone.borderline},
  ),
  FerritinCard(
    'no-guess',
    'supplements',
    'Не принимайте железо «на всякий случай»',
    'Лишнее железо не укрепляет здоровье, а при перегрузке может вредить печени и сердцу. Добавки нужны по результату анализа и назначению врача, а не по самочувствию.',
    'Если ферритин в норме, не начинайте препарат без обсуждения с врачом.',
    'high',
    zones: {FerritinZone.comfortable, FerritinZone.high},
  ),
  FerritinCard(
    'child-safety',
    'basics',
    'Храните добавки недоступно для детей',
    'Передозировка железом у детей опасна для жизни, даже от нескольких таблеток. Храните препараты в закрытой упаковке вне зоны доступа ребёнка.',
    'Уберите все добавки с железом повыше и подальше от детских рук.',
    'high',
  ),
  FerritinCard(
    'heavy-periods',
    'risks',
    'Обильные менструации — частая причина дефицита',
    'Обильные или долгие менструации расходуют железо быстрее, чем оно поступает, и запас восстанавливается медленнее. Это не норма, а повод найти причину вместе с гинекологом и обсудить контроль ферритина.',
    'Отметьте обильные дни в дневнике и покажите врачу даты последних менструаций.',
    'high',
    zones: {FerritinZone.veryLow, FerritinZone.low, FerritinZone.borderline},
  ),
  FerritinCard(
    'pregnancy',
    'special',
    'Беременность и планирование',
    'При планировании беременности и во время неё потребность в железе растёт, а контроль и дозу определяет врач. Не начинайте и не меняйте препарат самостоятельно, даже если ферритин кажется низким.',
    'Запишите дату следующего визита к врачу и покажите ему результаты анализов.',
    'high',
    modes: {'pregnancy'},
  ),
  FerritinCard(
    'hair',
    'symptoms',
    'Выпадение волос и ферритин',
    'Выпадение волос может быть связано с низким запасом железа, но волосы восстанавливаются медленно. Если выпадение сильное или началось внезапно, обсудите с врачом и другие возможные причины.',
    'Сфотографируйте проблемную зону сегодня и повторите снимок через 3 месяца.',
    'moderate',
    zones: {FerritinZone.veryLow, FerritinZone.low, FerritinZone.borderline},
  ),
  FerritinCard(
    'restless-legs',
    'symptoms',
    'Синдром беспокойных ног',
    'Неприятное желание двигать ногами в покое и вечером часто встречается при низком ферритине. Если симптомы мешают спать, расскажите о них врачу и проверьте запас железа.',
    'Отметьте выраженность симптома в чек-листе вечером.',
    'moderate',
    zones: {FerritinZone.veryLow, FerritinZone.low},
  ),
  FerritinCard(
    'cast-iron',
    'food',
    'Чугунная посуда помогает понемногу',
    'Приготовление в чугунной сковороде немного обогащает пищу железом. Это скромная помощь, а не замена анализу и лечению, если запас уже снижен.',
    'Приготовьте одно блюдо в чугунной посуде на этой неделе.',
    'limited',
    zones: {FerritinZone.veryLow, FerritinZone.low, FerritinZone.borderline},
  ),
  FerritinCard(
    'donor',
    'special',
    'Донорство крови',
    'Каждая донация расходует железо, и интервалы между донациями важны не меньше анализов. Планируйте сдачу крови с учётом ферритина и разрешительного заключения.',
    'Проверьте дату последней донации и запишите ферритин не позже чем за месяц до следующей.',
    'moderate',
    modes: {'donor'},
  ),
  FerritinCard(
    'sport',
    'special',
    'Спорт на выносливость',
    'Бег, велосипед и другие длительные нагрузки повышают потери железа с потом и через микротравмы. Спортсменам стоит смотреть ферритин, а не только гемоглобин.',
    'Добавьте ферритин в план контрольных анализов в период интенсивных тренировок.',
    'moderate',
    modes: {'sport'},
  ),
  FerritinCard(
    'antacids',
    'supplements',
    'Антациды и омепразол снижают усвоение',
    'Средства от изжоги и ингибиторы протонной помпы меняют кислотность желудка и могут ухудшать всасывание железа. Не отменяйте назначенные лекарства сами: если вы принимаете их постоянно, обсудите сочетание с врачом.',
    'Покажите врачу список всех постоянных лекарств и спросите, не мешают ли они железу.',
    'moderate',
    zones: {FerritinZone.veryLow, FerritinZone.low, FerritinZone.borderline},
  ),
  FerritinCard(
    'no-growth',
    'tests',
    'Если ферритин не растёт за 2–3 месяца',
    'Отсутствие прироста на приёме — повод искать причину, а не просто увеличивать дозу. Врач может проверить кровопотерю, ЖКТ, целиакию и другие причины.',
    'Сравните анализы до и через 8–12 недель приёма в одном месте.',
    'moderate',
    zones: {FerritinZone.veryLow, FerritinZone.low, FerritinZone.borderline},
  ),
  FerritinCard(
    'iv-iron',
    'supplements',
    'Внутривенное железо',
    'При непереносимости таблеток или отсутствии эффекта врач может рассмотреть внутривенное железо. Это медицинская процедура, и решение принимает только специалист.',
    'Если таблетки плохо переносятся, спросите врача о доступных вариантах.',
    'moderate',
    zones: {FerritinZone.veryLow, FerritinZone.low, FerritinZone.borderline},
  ),
  FerritinCard(
    'plate',
    'food',
    'Тарелка дня с железом и витамином C',
    'Пример: чечевица с болгарским перцем, тофу с цитрусовым салатом или рыба с картофелем и квашеной капустой. Стакан апельсинового сока или киви на десерт усилит усвоение.',
    'Соберите одну тарелку из этого примера на обед.',
    'limited',
    modes: {'vegetarian'},
    zones: {FerritinZone.veryLow, FerritinZone.low, FerritinZone.borderline},
  ),
  FerritinCard(
    'lab-sheet',
    'tests',
    'Как читать бланк анализа',
    'В бланке кроме ферритина могут быть сывороточное железо, ОЖСС или ТЖСС и насыщение трансферрина. Смотрите их вместе с ферритином и СРБ, а не по одному числу.',
    'Запишите СРБ рядом с ферритином, если он есть в бланке.',
    'moderate',
  ),
];

bool ferritinCardRelevant(
  FerritinCard card,
  FerritinZone? zone,
  Set<String> modes,
) =>
    card.modes.any(modes.contains) ||
    (zone != null && card.zones.contains(zone));

/// Relevant cards come first, otherwise author order is kept.
List<FerritinCard> orderedFerritinCards(
  FerritinZone? zone,
  Set<String> modes, {
  String category = 'all',
}) {
  final list = ferritinCards
      .where((c) => category == 'all' || c.category == category)
      .toList();
  final hot = list.where((c) => ferritinCardRelevant(c, zone, modes)).toList();
  final rest = list
      .where((c) => !ferritinCardRelevant(c, zone, modes))
      .toList();
  return [...hot, ...rest];
}

List<String> personalizedFerritinAdvice(
  FerritinZone? zone,
  Set<String> modes, {
  bool crpElevated = false,
}) => [
  if (zone == FerritinZone.veryLow)
    'Запас железа сильно снижен. Обсудите с врачом причину дефицита и схему лечения, не откладывая.'
  else if (zone == FerritinZone.low)
    'Запас ниже комфортного. Обычно нужны приём железа по назначению врача и контрольный анализ через 8–12 недель.'
  else if (zone == FerritinZone.borderline)
    'Пограничный запас: симптомы всё ещё возможны. Обсудите с врачом, нужен ли приём железа и повторный анализ.'
  else if (zone == FerritinZone.comfortable)
    'Запас в комфортном диапазоне. Поддерживайте его едой и не начинайте железо без анализа и врача.'
  else if (zone == FerritinZone.high)
    'Ферритин высокий. Обсудите с врачом воспаление, заболевания печени и возможную перегрузку железом.',
  if (crpElevated) 'СРБ повышен: на фоне воспаления ферритин может быть ложно нормальным или высоким.',
  if (modes.contains('pregnancy')) 'Беременность или планирование: потребность в железе выше, контроль и дозу определяет врач.',
  if (modes.contains('vegetarian')) 'Вегетарианский рацион: сочетайте растительное железо с витамином C и следите за ферритином.',
  if (modes.contains('donor')) 'Донорство крови: выдерживайте интервалы и проверяйте ферритин до следующей донации.',
  if (modes.contains('sport')) 'Интенсивный спорт: потери железа растут, поэтому смотрите ферритин, а не только гемоглобин.',
];
