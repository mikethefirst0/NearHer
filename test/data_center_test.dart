import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Text;
import 'package:nearher/care_collection.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/data_center.dart';
import 'package:nearher/data_center_ui.dart';
import 'package:nearher/ferritin.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/lang.dart' hide Text;
import 'package:nearher/main.dart';
import 'package:nearher/preferences.dart';
import 'package:nearher/style.dart';

final today = DateTime.utc(2026, 12, 28);
final december = DataPeriod(
  from: DateTime.utc(2026, 12, 1),
  to: DateTime.utc(2026, 12, 31),
);

FerritinSupplement supplement(String id, String startedOn) =>
    FerritinSupplement(
      id: id,
      drug: 'Iron 50',
      doseMg: 50,
      schedule: 'daily',
      time: '08:00',
      reminder: true,
      startedOn: startedOn,
    );

Journal sample() {
  final j = Journal()
    ..partner = false
    ..discreet = true
    ..requestDay = '2026-12-25';
  j.entries.addAll({
    '2026-12-01': {
      'pain': 3,
      'sleepMinutes': 420,
      'tags': ['alpha'],
    },
    '2026-11-30': {'mood': 4},
  });
  j.days.addAll({'2026-12-10', '2026-11-10'});
  j.excluded.addAll({'2026-12-11', '2026-11-11'});
  j.feelings.addAll({'2026-12-05': 'normal_day', '2026-11-05': 'low_energy'});
  j.habits.addAll({'2026-12-06:water', '2026-12-07:rest', '2026-11-06:water'});
  j.dates.addAll({'План декабря': '2026-12-20', 'План ноября': '2026-11-20'});
  j.ferritin
    ..addReading(const FerritinReading(date: '2026-12-15', value: 22))
    ..addReading(const FerritinReading(date: '2026-11-15', value: 18))
    ..addSupplement(supplement('dec', '2026-12-12'))
    ..addSupplement(supplement('nov', '2026-11-12'))
    ..setCheck('2026-12-18', const SymptomCheck(scores: {'fatigue': 2}))
    ..setCheck('2026-11-18', const SymptomCheck(scores: {'hairLoss': 1}));
  j.ferritin
    ..modes.add('pregnancy')
    ..readCards.add('storage')
    ..usefulCards.add('vitamin-c')
    ..clots = true
    ..frequentChange = true
    ..partnerShare = true
    ..followUpWeeks = 12;
  j.partnerDates.addAll({
    'Дата декабря': '2026-12-22',
    'Дата ноября': '2026-11-22',
  });
  j.practice.addAll({'2026-12-23:0', '2026-12-24:1', '2026-11-23:2'});
  j.chapters.addAll({'0', '1'});
  j.requests.addAll({'warm_tea', 'walk'});
  j.ownerCollection
    ..saved.add('listen')
    ..tried.add('finish')
    ..free = true
    ..credit(2);
  j.partnerCollection
    ..saved.add('listen')
    ..tried.add('away')
    ..free = true;
  j.partnerCollection.credit(j.partnerCredit);
  j.notes.add('support note');
  return j;
}

const decCounts = {
  DataKind.diary: 1,
  DataKind.cycle: 2,
  DataKind.mood: 1,
  DataKind.habits: 2,
  DataKind.plans: 1,
  DataKind.ferritin: 3,
  DataKind.pair: 6,
};

const allCounts = {
  DataKind.diary: 2,
  DataKind.cycle: 4,
  DataKind.mood: 2,
  DataKind.habits: 3,
  DataKind.plans: 2,
  DataKind.ferritin: 11,
  DataKind.pair: 14,
};

Map<DataKind, int> counts(DataPreview preview) => {
  for (final item in preview.items) item.kind: item.count,
};

Finder key(String id) => find.byKey(ValueKey(id));

Future<void> reveal(WidgetTester t, Finder finder) async {
  await t.ensureVisible(finder);
  await t.pumpAndSettle();
}

Future<void> tap(WidgetTester t, Finder finder) async {
  await reveal(t, finder);
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<void> pumpPage(
  WidgetTester t,
  Journal j, {
  ValueChanged<VoidCallback>? change,
}) async {
  t.view.physicalSize = const Size(360, 760);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    MaterialApp(
      theme: palette(false, Journal.themes.first, false),
      home: DataCenterPage(j, today, change ?? (action) => action()),
    ),
  );
  await t.pumpAndSettle();
}

Set<String> leftovers(WidgetTester t) => {
  for (final w in t.widgetList<RichText>(find.byType(RichText)))
    if (untranslated(w.text.toPlainText())) w.text.toPlainText(),
  for (final w in t.widgetList<Tooltip>(find.byType(Tooltip)))
    if (untranslated(w.message ?? '')) w.message!,
}..remove('Русский');

void main() {
  test('DataPeriod uses inclusive civil-day boundaries', () {
    final period = DataPeriod.lastDays(DateTime.utc(2026, 12, 28, 23, 59), 30);
    expect(iso(period.from!), '2026-11-29');
    expect(iso(period.to!), '2026-12-28');
    expect(period.includes('2026-11-29'), isTrue);
    expect(period.includes('2026-12-28'), isTrue);
    expect(period.includes('2026-11-28'), isFalse);
    expect(period.includes('2026-12-29'), isFalse);
    expect(const DataPeriod().all, isTrue);
    expect(period.all, isFalse);
    expect(() => DataPeriod.lastDays(today, 0), throwsArgumentError);
  });

  test('Preview counts each category inside a period and all time', () {
    final j = sample();
    for (final entry in decCounts.entries) {
      expect(
        dataKindCount(j, entry.key, december),
        entry.value,
        reason: entry.key.name,
      );
    }
    final dec = previewData(j, DataKind.values.toSet(), december);
    expect(counts(dec), decCounts);
    expect(dec.total, 16);

    final all = previewData(j, DataKind.values.toSet(), const DataPeriod());
    expect(counts(all), allCounts);
    expect(all.total, 38);

    expect(
      previewData(
        j,
        {DataKind.mood},
        DataPeriod(
          from: DateTime.utc(2020, 1, 1),
          to: DateTime.utc(2020, 1, 31),
        ),
      ).empty,
      isTrue,
    );
  });

  test('Range deletion matches preview, isolates records and undoes fully', () {
    final j = sample();
    final before = jsonEncode(j.json());
    final sizeBefore = dataSizeBytes(j);
    final kinds = DataKind.values.toSet();
    final preview = previewData(j, kinds, december);
    final undo = DataUndo.capture(j, kinds);

    expect(deleteData(j, kinds, december), preview.total);
    expect(dataSizeBytes(j), lessThan(sizeBefore));
    expect(previewData(j, kinds, december).empty, isTrue);

    expect(j.entries.keys, ['2026-11-30']);
    expect(j.days, {'2026-11-10'});
    expect(j.excluded, {'2026-11-11'});
    expect(j.feelings.keys, ['2026-11-05']);
    expect(j.habits, {'2026-11-06:water'});
    expect(j.dates.keys, ['План ноября']);
    expect(j.ferritin.readings.single.date, '2026-11-15');
    expect(j.ferritin.supplements.single.startedOn, '2026-11-12');
    expect(j.ferritin.checks.keys, ['2026-11-18']);
    expect(j.ferritin.modes, {'pregnancy'});
    expect(j.ferritin.readCards, {'storage'});
    expect(j.ferritin.usefulCards, {'vitamin-c'});
    expect(j.ferritin.clots, isTrue);
    expect(j.ferritin.frequentChange, isTrue);
    expect(j.ferritin.partnerShare, isTrue);
    expect(j.ferritin.followUpWeeks, 12);
    expect(j.partnerDates.keys, ['Дата ноября']);
    expect(j.practice, {'2026-11-23:2'});
    expect(j.requests, isEmpty);
    expect(j.requestDay, isNull);
    expect(j.chapters, {'0', '1'});
    expect(j.ownerCollection.saved, {'listen'});
    expect(j.partnerCollection.saved, {'listen'});
    expect(j.notes, ['support note']);

    undo.restore(j);
    expect(jsonEncode(j.json()), before);
  });

  test('All-time deletion clears records and undo restores unlock state', () {
    final j = sample();
    final before = jsonEncode(j.json());
    final kinds = DataKind.values.toSet();
    final preview = previewData(j, kinds, const DataPeriod());
    final undo = DataUndo.capture(j, kinds);

    expect(deleteData(j, kinds, const DataPeriod()), preview.total);
    expect(previewData(j, kinds, const DataPeriod()).empty, isTrue);
    expect(j.entries, isEmpty);
    expect(j.days, isEmpty);
    expect(j.excluded, isEmpty);
    expect(j.feelings, isEmpty);
    expect(j.habits, isEmpty);
    expect(j.dates, isEmpty);
    expect(j.ferritin.readings, isEmpty);
    expect(j.ferritin.supplements, isEmpty);
    expect(j.ferritin.checks, isEmpty);
    expect(j.ferritin.modes, isEmpty);
    expect(j.ferritin.readCards, isEmpty);
    expect(j.ferritin.usefulCards, isEmpty);
    expect(j.ferritin.clots, isFalse);
    expect(j.ferritin.frequentChange, isFalse);
    expect(j.ferritin.partnerShare, isTrue);
    expect(j.ferritin.followUpWeeks, 12);
    expect(j.partnerDates, isEmpty);
    expect(j.practice, isEmpty);
    expect(j.chapters, isEmpty);
    expect(j.requests, isEmpty);
    expect(j.requestDay, isNull);
    for (final collection in [j.ownerCollection, j.partnerCollection]) {
      expect(collection.tried, isEmpty);
      expect(collection.saved, isEmpty);
      expect(collection.free, isFalse);
      expect(collection.earned, 0);
    }
    expect(j.discreet, isTrue);
    expect(j.notes, ['support note']);

    undo.restore(j);
    expect(jsonEncode(j.json()), before);
    expect(j.ownerCollection.free, isTrue);
    expect(j.ownerCollection.earned, 3);
    expect(j.partnerCollection.free, isTrue);
    expect(j.partnerCollection.earned, 6);
  });

  test('Malformed date strings are ignored by ranges and cleared all time', () {
    final j = Journal();
    j.habits.addAll({'short', 'not-a-date:x', '2026-12-05:water'});
    j.practice.addAll({'old', 'bad-date:1', '2026-12-04:0'});
    j.partnerDates['Повреждено'] = 'bad-date';
    j.dates['Повреждено'] = 'bad-date';
    j.entries['bad-date'] = {'pain': 1};
    j.requestDay = 'bad-date';

    expect(dataKindCount(j, DataKind.habits, december), 1);
    expect(dataKindCount(j, DataKind.plans, december), 0);
    expect(dataKindCount(j, DataKind.diary, december), 0);
    expect(dataKindCount(j, DataKind.pair, december), 1);

    final kinds = DataKind.values.toSet();
    expect(() => previewData(j, kinds, december), returnsNormally);
    final decPreview = previewData(j, kinds, december);
    expect(deleteData(j, kinds, december), decPreview.total);
    expect(j.habits, {'short', 'not-a-date:x'});
    expect(j.practice, {'old', 'bad-date:1'});
    expect(j.partnerDates['Повреждено'], 'bad-date');
    expect(j.dates['Повреждено'], 'bad-date');
    expect(j.entries.containsKey('bad-date'), isTrue);
    expect(j.requestDay, 'bad-date');

    final all = previewData(j, kinds, const DataPeriod());
    expect(all.total, 8);
    expect(deleteData(j, kinds, const DataPeriod()), all.total);
    expect(j.habits, isEmpty);
    expect(j.practice, isEmpty);
    expect(j.partnerDates, isEmpty);
    expect(j.dates, isEmpty);
    expect(j.entries, isEmpty);
    expect(j.requestDay, isNull);
    expect(previewData(j, kinds, const DataPeriod()).empty, isTrue);
  });

  test('Clear helpers reset ferritin and care progress', () {
    final j = sample();
    j.ferritin.clear();
    expect(j.ferritin.readings, isEmpty);
    expect(j.ferritin.supplements, isEmpty);
    expect(j.ferritin.checks, isEmpty);
    expect(j.ferritin.modes, isEmpty);
    expect(j.ferritin.readCards, isEmpty);
    expect(j.ferritin.usefulCards, isEmpty);
    expect(j.ferritin.clots, isFalse);
    expect(j.ferritin.frequentChange, isFalse);
    expect(j.ferritin.partnerShare, isFalse);
    expect(j.ferritin.followUpWeeks, FerritinData.defaultFollowUpWeeks);

    final collection = CareCollection()
      ..saved.add('listen')
      ..tried.add('finish')
      ..free = true
      ..credit(3);
    expect(collection.earned, greaterThan(0));
    collection.clear();
    expect(collection.saved, isEmpty);
    expect(collection.tried, isEmpty);
    expect(collection.free, isFalse);
    expect(collection.earned, 0);
  });

  testWidgets('Empty journal shows a complete empty state', (t) async {
    final j = Journal()..partner = false;
    await pumpPage(t, j);
    expect(find.text('Пока нечего удалять'), findsOneWidget);
    expect(key('data-back'), findsOneWidget);
    expect(key('data-delete'), findsNothing);
    expect(find.text('Что хранится на устройстве'), findsNothing);
  });

  testWidgets('Preview, cancel, confirm, delete and undo keep exact scope', (
    t,
  ) async {
    final j = Journal()
      ..partner = false
      ..discreet = true;
    j.entries['2026-12-21'] = {'pain': 4};
    j.feelings['2026-12-20'] = 'normal_day';
    var writes = 0;
    await pumpPage(
      t,
      j,
      change: (action) {
        action();
        writes++;
      },
    );

    expect(find.text('Что хранится на устройстве'), findsOneWidget);
    expect(key('data-size'), findsOneWidget);
    expect(find.text('Отметьте хотя бы одну категорию.'), findsOneWidget);
    expect(key('data-delete'), findsNothing);

    await tap(t, key('data-kind-diary'));
    expect(key('data-preview-diary'), findsOneWidget);
    expect(key('data-preview-mood'), findsNothing);
    expect(find.text('1 день с записью'), findsWidgets);
    expect(key('data-delete'), findsOneWidget);

    await tap(t, key('data-delete'));
    expect(find.text('Удалить выбранные данные?'), findsOneWidget);
    await tap(t, find.text('Отмена'));
    expect(find.text('Удалить выбранные данные?'), findsNothing);
    expect(j.entries, contains('2026-12-21'));
    expect(writes, 0);

    await tap(t, key('data-delete'));
    await tap(t, key('data-confirm'));
    expect(writes, 1);
    expect(j.entries, isEmpty);
    expect(j.feelings, {'2026-12-20': 'normal_day'});
    expect(j.discreet, isTrue);
    expect(find.text('Удаление завершено'), findsOneWidget);
    expect(key('data-removed'), findsOneWidget);
    expect(key('data-undo'), findsOneWidget);

    await tap(t, key('data-undo'));
    expect(writes, 2);
    expect(j.entries, contains('2026-12-21'));
    expect(find.text('Данные восстановлены'), findsOneWidget);
    expect(key('data-undo'), findsNothing);
  });

  testWidgets('Deleting the last data keeps undo visible and restorable', (
    t,
  ) async {
    final j = Journal()..partner = false;
    j.entries['2026-12-21'] = {'pain': 4};
    await pumpPage(t, j);
    await tap(t, key('data-kind-diary'));
    await tap(t, key('data-delete'));
    await tap(t, key('data-confirm'));

    expect(j.entries, isEmpty);
    expect(find.text('Записей не осталось'), findsOneWidget);
    expect(find.text('Пока нечего удалять'), findsNothing);
    expect(key('data-undo'), findsOneWidget);

    await tap(t, key('data-undo'));
    expect(j.entries, contains('2026-12-21'));
    expect(find.text('Данные восстановлены'), findsOneWidget);
    expect(find.text('Что хранится на устройстве'), findsOneWidget);
  });

  testWidgets('Deleting from a scrolled page brings the result into view', (
    t,
  ) async {
    final j = sample();
    await pumpPage(t, j);
    await tap(t, key('data-period-all'));
    await tap(t, key('data-kind-diary'));
    await reveal(t, key('data-delete'));
    final scrollable = t.state<ScrollableState>(
      find
          .descendant(of: key('data-scroll'), matching: find.byType(Scrollable))
          .first,
    );
    expect(scrollable.position.pixels, greaterThan(0));
    expect(find.text('Удаление завершено'), findsNothing);

    await t.tap(key('data-delete'));
    await t.pumpAndSettle();
    await t.tap(key('data-confirm'));
    await t.pumpAndSettle();

    expect(scrollable.position.pixels, 0);
    expect(find.text('Удаление завершено').hitTestable(), findsOneWidget);
    expect(key('data-undo').hitTestable(), findsOneWidget);
  });

  testWidgets('Custom range validates dates, resets and offers all time', (
    t,
  ) async {
    final j = Journal()..partner = false;
    j.entries['2026-12-21'] = {'pain': 4};
    j.entries['2026-11-30'] = {'mood': 3};
    await pumpPage(t, j);

    await tap(t, key('data-period-custom'));
    await reveal(t, key('data-range-from'));
    expect(
      t.widget<TextField>(key('data-range-from')).controller!.text,
      '2026-11-29',
    );
    expect(
      t.widget<TextField>(key('data-range-to')).controller!.text,
      '2026-12-28',
    );

    await t.enterText(key('data-range-from'), '2026-13-40');
    await t.pumpAndSettle();
    expect(key('data-range-error'), findsOneWidget);
    expect(find.text('Укажите даты в формате ГГГГ-ММ-ДД'), findsOneWidget);
    expect(key('data-delete'), findsNothing);

    await tap(t, key('data-range-reset'));
    expect(key('data-range-error'), findsNothing);
    expect(t.widget<ChoiceChip>(key('data-period-last30')).selected, isTrue);

    await tap(t, key('data-period-custom'));
    await reveal(t, key('data-range-from'));
    await t.enterText(key('data-range-from'), '2026-12-20');
    await reveal(t, key('data-range-to'));
    await t.enterText(key('data-range-to'), '2026-12-10');
    await t.pumpAndSettle();
    expect(find.text('Начало диапазона позже конца'), findsOneWidget);

    await reveal(t, key('data-range-from'));
    await t.enterText(key('data-range-from'), '2020-01-01');
    await reveal(t, key('data-range-to'));
    await t.enterText(key('data-range-to'), '2020-01-31');
    await t.pumpAndSettle();
    expect(key('data-range-error'), findsNothing);
    await tap(t, key('data-kind-diary'));
    expect(
      find.text('В выбранном периоде нет подходящих записей.'),
      findsOneWidget,
    );
    expect(key('data-choose-all'), findsOneWidget);

    await tap(t, key('data-choose-all'));
    expect(t.widget<ChoiceChip>(key('data-period-all')).selected, isTrue);
    expect(key('data-preview-diary'), findsOneWidget);
    expect(find.text('2 дня с записями'), findsWidgets);
    expect(key('data-delete'), findsOneWidget);
  });

  testWidgets(
    'All-time deletion via UI clears every category and preserves settings',
    (t) async {
      final j = sample();
      await pumpPage(t, j);
      await tap(t, key('data-period-all'));
      for (final kind in DataKind.values) {
        await tap(t, key('data-kind-${kind.name}'));
      }
      expect(key('data-preview-total'), findsOneWidget);
      expect(find.text('38 записей'), findsWidgets);

      await tap(t, key('data-delete'));
      await tap(t, key('data-confirm'));
      expect(
        previewData(j, DataKind.values.toSet(), const DataPeriod()).empty,
        isTrue,
      );
      expect(j.entries, isEmpty);
      expect(j.partnerCollection.earned, 0);
      expect(j.ferritin.followUpWeeks, 12);
      expect(j.ferritin.partnerShare, isTrue);
      expect(j.discreet, isTrue);
      expect(j.notes, ['support note']);
      expect(key('data-undo'), findsOneWidget);
    },
  );

  for (final partner in [false, true]) {
    testWidgets(
      'Settings entry opens the data center and returns, partner=$partner',
      (t) async {
        final j = Journal()..partner = partner;
        t.view.physicalSize = const Size(360, 720);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        await t.pumpWidget(NearHerApp(j, (_) async {}));
        await t.pumpAndSettle();
        await tap(t, find.byTooltip('Настройки'));
        expect(find.byType(SettingsPage), findsOneWidget);
        await t.enterText(key('settings-search'), 'центр управления');
        await t.pumpAndSettle();
        expect(key('open-data-center'), findsOneWidget);
        await tap(t, key('open-data-center'));
        expect(find.byType(DataCenterPage), findsOneWidget);
        expect(find.text('Центр управления данными'), findsOneWidget);
        expect(find.text('Пока нечего удалять'), findsOneWidget);
        await tap(t, key('data-back'));
        expect(find.byType(DataCenterPage), findsNothing);
        expect(find.byType(SettingsPage), findsOneWidget);
      },
    );
  }

  testWidgets('English data center has no untranslated text', (t) async {
    systemLanguage = () => 'en';
    english = true;
    addTearDown(() {
      systemLanguage = () => 'ru';
      english = false;
    });
    final empty = Journal()..partner = false;
    await pumpPage(t, empty);
    expect(leftovers(t), isEmpty);

    final j = Journal()..partner = false;
    j.entries['2026-12-21'] = {'pain': 4};
    await pumpPage(t, j);
    await tap(t, key('data-period-custom'));
    await reveal(t, key('data-range-from'));
    await t.enterText(key('data-range-from'), 'bad');
    await t.pumpAndSettle();
    expect(find.text('Enter dates as YYYY-MM-DD'), findsOneWidget);
    expect(leftovers(t), isEmpty);

    await tap(t, key('data-range-reset'));
    await tap(t, key('data-kind-diary'));
    expect(find.text('Delete selected'), findsOneWidget);
    expect(leftovers(t), isEmpty);

    await tap(t, key('data-delete'));
    expect(find.text('Delete selected data?'), findsOneWidget);
    expect(leftovers(t), isEmpty);
    await tap(t, key('data-confirm'));
    expect(find.text('Deletion complete'), findsOneWidget);
    expect(leftovers(t), isEmpty);
    await tap(t, key('data-undo'));
    expect(find.text('Data restored'), findsOneWidget);
    expect(leftovers(t), isEmpty);
  });

  testWidgets('Compact screen with 200% text has no layout exceptions', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final j = sample();
    await t.pumpWidget(
      MaterialApp(
        theme: palette(false, Journal.themes.first, false),
        home: DataCenterPage(j, today, (action) => action()),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);

    await tap(t, key('data-period-all'));
    for (final kind in DataKind.values) {
      await tap(t, key('data-kind-${kind.name}'));
    }
    expect(t.takeException(), isNull);
    await tap(t, key('data-delete'));
    expect(find.text('Удалить выбранные данные?'), findsOneWidget);
    expect(t.takeException(), isNull);
    await tap(t, key('data-confirm'));
    expect(t.takeException(), isNull);
    await tap(t, key('data-undo'));
    expect(t.takeException(), isNull);

    final scroll = key('data-scroll');
    await reveal(t, scroll);
    for (var i = 0; i < 12; i++) {
      await t.drag(scroll, const Offset(0, -260));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull, reason: 'drag $i');
    }
  });

  test('Open-ended periods bound only one side and reject bad dates', () {
    final fromOnly = DataPeriod(from: DateTime.utc(2026, 12, 10));
    expect(fromOnly.all, isFalse);
    expect(fromOnly.includes('2026-12-10'), isTrue);
    expect(fromOnly.includes('2026-12-09'), isFalse);
    expect(fromOnly.includes('2030-01-01'), isTrue);

    final toOnly = DataPeriod(to: DateTime.utc(2026, 12, 10));
    expect(toOnly.all, isFalse);
    expect(toOnly.includes('2026-12-10'), isTrue);
    expect(toOnly.includes('2026-12-11'), isFalse);
    expect(toOnly.includes('2000-01-01'), isTrue);

    final oneDay = DataPeriod(
      from: DateTime.utc(2026, 12, 10),
      to: DateTime.utc(2026, 12, 10),
    );
    expect(oneDay.includes('2026-12-10'), isTrue);
    expect(oneDay.includes('2026-12-09'), isFalse);
    expect(oneDay.includes('2026-12-11'), isFalse);

    expect(() => fromOnly.includes('bad'), throwsFormatException);
    expect(() => fromOnly.includes('2026-02-30'), throwsFormatException);
    expect(() => DataPeriod.lastDays(today, -5), throwsArgumentError);
  });

  test(
    'Empty selection neither previews nor deletes and labels cover kinds',
    () {
      final j = sample();
      final before = jsonEncode(j.json());
      final empty = previewData(j, const <DataKind>{}, december);
      expect(empty.items, isEmpty);
      expect(empty.empty, isTrue);
      expect(empty.total, 0);
      expect(deleteData(j, const <DataKind>{}, december), 0);
      expect(deleteData(j, const <DataKind>{}, const DataPeriod()), 0);
      expect(jsonEncode(j.json()), before);
      for (final kind in DataKind.values) {
        expect(dataKindLabels[kind], isNotEmpty, reason: kind.name);
        expect(dataKindHints[kind], isNotEmpty, reason: kind.name);
      }
      expect(dataKindLabels.values.toSet().length, DataKind.values.length);
      expect(dataKindHints.values.toSet().length, DataKind.values.length);
    },
  );

  test('Ninety-day window keeps the boundary day and drops the day before', () {
    final j = Journal();
    for (final day in ['2026-12-28', '2026-09-30', '2026-09-29']) {
      j.entries[day] = {'pain': 1};
    }
    final period = DataPeriod.lastDays(today, 90);
    expect(iso(period.from!), '2026-09-30');
    expect(iso(period.to!), '2026-12-28');
    expect(dataKindCount(j, DataKind.diary, period), 2);
    final undo = DataUndo.capture(j, {DataKind.diary});
    expect(deleteData(j, {DataKind.diary}, period), 2);
    expect(j.entries.keys, ['2026-09-29']);
    undo.restore(j);
    expect(j.entries.length, 3);
  });

  test('DataUndo restores only the categories captured by one operation', () {
    final j = sample();
    final undoDiary = DataUndo.capture(j, {DataKind.diary});
    expect(deleteData(j, {DataKind.diary}, const DataPeriod()), 2);
    final undoMood = DataUndo.capture(j, {DataKind.mood});
    expect(deleteData(j, {DataKind.mood}, const DataPeriod()), 2);

    // The later snapshot brings back mood only; the diary stays deleted.
    undoMood.restore(j);
    expect(j.feelings.keys.toSet(), {'2026-12-05', '2026-11-05'});
    expect(j.entries, isEmpty);

    // The earlier snapshot still holds its own category.
    undoDiary.restore(j);
    expect(j.entries.keys.toSet(), {'2026-12-01', '2026-11-30'});
    expect(j.feelings.length, 2);
  });

  test('Pair range deletion ties shared requests to their request day', () {
    final j = sample()..requestDay = '2026-10-05';
    final ownerEarned = j.ownerCollection.earned;
    final partnerEarned = j.partnerCollection.earned;
    expect(ownerEarned, greaterThan(0));
    expect(partnerEarned, greaterThan(0));

    // December leaves the request day out, so only dates and practices go.
    expect(dataKindCount(j, DataKind.pair, december), 3);
    expect(deleteData(j, {DataKind.pair}, december), 3);
    expect(j.partnerDates.keys, ['Дата ноября']);
    expect(j.practice, {'2026-11-23:2'});
    expect(j.requests, {'warm_tea', 'walk'});
    expect(j.requestDay, '2026-10-05');
    expect(j.chapters, {'0', '1'});
    expect(j.ownerCollection.earned, ownerEarned);
    expect(j.partnerCollection.earned, partnerEarned);

    // October covers only the request day, so the requests go with it.
    final october = DataPeriod(
      from: DateTime.utc(2026, 10, 1),
      to: DateTime.utc(2026, 10, 31),
    );
    expect(dataKindCount(j, DataKind.pair, october), 3);
    expect(deleteData(j, {DataKind.pair}, october), 3);
    expect(j.requests, isEmpty);
    expect(j.requestDay, isNull);
    expect(j.chapters, {'0', '1'});
    expect(j.ownerCollection.saved, {'listen'});
    expect(j.partnerCollection.saved, {'listen'});
    expect(j.ownerCollection.earned, ownerEarned);
    expect(j.partnerCollection.earned, partnerEarned);
  });

  test('Date-prefixed habits and practices at the ten-character boundary', () {
    final j = Journal();
    j.habits.addAll({
      '2026-12-05',
      '2026-12-05:water',
      '2026-12-5:x',
      'bad-date:1',
    });
    j.practice.addAll({
      '2026-12-06',
      '2026-12-06:1',
      '2026-12-6:x',
      'bad-date:1',
    });
    expect(dataKindCount(j, DataKind.habits, december), 2);
    expect(dataKindCount(j, DataKind.pair, december), 2);

    final kinds = {DataKind.habits, DataKind.pair};
    expect(deleteData(j, kinds, december), 4);
    expect(j.habits, {'2026-12-5:x', 'bad-date:1'});
    expect(j.practice, {'2026-12-6:x', 'bad-date:1'});
  });

  test('Journal size is UTF-8 JSON bytes', () {
    final cyrillic = Journal();
    cyrillic.entries['2026-12-01'] = {'note': 'ёж'};
    final ascii = Journal();
    ascii.entries['2026-12-01'] = {'note': 'ez'};

    expect(
      dataSizeBytes(cyrillic),
      utf8.encode(jsonEncode(cyrillic.json())).length,
    );
    expect(dataSizeBytes(cyrillic) - dataSizeBytes(ascii), 2);
    final before = dataSizeBytes(cyrillic);
    cyrillic.entries['2026-12-02'] = {'note': 'ёж'};
    expect(dataSizeBytes(cyrillic), greaterThan(before));
  });

  testWidgets(
    'Ninety-day preset respects its boundary and unchecking clears preview',
    (t) async {
      final j = Journal()..partner = false;
      j.entries['2026-12-28'] = {'pain': 1};
      j.entries['2026-09-30'] = {'pain': 1};
      j.entries['2026-09-29'] = {'pain': 1};
      await pumpPage(t, j);
      await tap(t, key('data-kind-diary'));

      // Default 30-day window covers only today's entry.
      expect(key('data-preview-diary'), findsOneWidget);
      expect(find.text('1 день с записью'), findsWidgets);

      await tap(t, key('data-period-last90'));
      expect(find.text('2 дня с записями'), findsWidgets);
      expect(key('data-delete'), findsOneWidget);

      await tap(t, key('data-period-all'));
      expect(find.text('3 дня с записями'), findsWidgets);

      await tap(t, key('data-kind-diary'));
      expect(key('data-preview-diary'), findsNothing);
      expect(key('data-preview-total'), findsNothing);
      expect(key('data-delete'), findsNothing);
      expect(find.text('Отметьте хотя бы одну категорию.'), findsOneWidget);
    },
  );

  testWidgets(
    'A second deletion replaces the undo snapshot and resets selection',
    (t) async {
      final j = Journal()..partner = false;
      j.entries['2026-12-21'] = {'pain': 4};
      j.entries['2026-12-22'] = {'pain': 2};
      j.feelings['2026-12-20'] = 'normal_day';
      await pumpPage(t, j);

      await tap(t, key('data-kind-diary'));
      await tap(t, key('data-delete'));
      await tap(t, key('data-confirm'));
      expect(
        find.descendant(
          of: key('data-removed'),
          matching: find.text('2 записи'),
        ),
        findsOneWidget,
      );
      expect(t.widget<CheckboxListTile>(key('data-kind-diary')).value, isFalse);
      expect(key('data-preview-diary'), findsNothing);
      expect(j.entries, isEmpty);

      await tap(t, key('data-kind-mood'));
      await tap(t, key('data-delete'));
      await tap(t, key('data-confirm'));
      expect(
        find.descendant(
          of: key('data-removed'),
          matching: find.text('1 запись'),
        ),
        findsOneWidget,
      );
      expect(j.entries, isEmpty);
      expect(j.feelings, isEmpty);

      // Undo belongs to the second deletion only.
      await tap(t, key('data-undo'));
      expect(j.feelings, {'2026-12-20': 'normal_day'});
      expect(j.entries, isEmpty);
      expect(find.text('Данные восстановлены'), findsOneWidget);
      expect(key('data-undo'), findsNothing);
    },
  );

  testWidgets(
    'Whitespace-padded custom range works and preset switch clears error',
    (t) async {
      final j = Journal()..partner = false;
      j.entries['2026-12-21'] = {'pain': 4};
      await pumpPage(t, j);
      await tap(t, key('data-period-custom'));
      await reveal(t, key('data-range-from'));
      await t.enterText(key('data-range-from'), ' 2026-12-01 ');
      await reveal(t, key('data-range-to'));
      await t.enterText(key('data-range-to'), ' 2026-12-31 ');
      await t.pumpAndSettle();
      expect(key('data-range-error'), findsNothing);

      await tap(t, key('data-kind-diary'));
      expect(find.text('1 день с записью'), findsWidgets);
      expect(key('data-delete'), findsOneWidget);

      await reveal(t, key('data-range-from'));
      await t.enterText(key('data-range-from'), '2026-12-32');
      await t.pumpAndSettle();
      expect(key('data-range-error'), findsOneWidget);
      expect(
        find.text('Исправьте диапазон, чтобы увидеть точный состав удаления.'),
        findsOneWidget,
      );
      expect(key('data-delete'), findsNothing);

      await tap(t, key('data-period-all'));
      expect(key('data-range-error'), findsNothing);
      expect(key('data-range-from'), findsNothing);
      expect(key('data-preview-diary'), findsOneWidget);
      expect(key('data-delete'), findsOneWidget);
    },
  );

  testWidgets('Confirmation dialog lists the exact per-category counts', (
    t,
  ) async {
    final j = Journal()..partner = false;
    j.entries['2026-12-21'] = {'pain': 4};
    j.feelings['2026-12-20'] = 'normal_day';
    await pumpPage(t, j);
    await tap(t, key('data-kind-diary'));
    await tap(t, key('data-kind-mood'));
    expect(find.text('2 записи'), findsWidgets);

    await tap(t, key('data-delete'));
    final dialog = find.byType(AlertDialog);
    expect(dialog, findsOneWidget);
    expect(
      find.descendant(of: dialog, matching: find.text('Дневник')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('1 день с записью')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('Настроение дня')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: dialog, matching: find.text('1 день')),
      findsOneWidget,
    );

    await tap(t, find.descendant(of: dialog, matching: find.text('Отмена')));
    expect(dialog, findsNothing);
    expect(j.entries, contains('2026-12-21'));
    expect(j.feelings, contains('2026-12-20'));
  });

  testWidgets('Journal size label shows kilobytes with a decimal comma', (
    t,
  ) async {
    // Even the smallest non-empty journal serializes above 1 KB.
    final small = Journal()..partner = false;
    small.entries['2026-12-21'] = {'pain': 4};
    final smallBytes = dataSizeBytes(small);
    expect(smallBytes, greaterThanOrEqualTo(1024));
    await pumpPage(t, small);
    final smallLabel = '${comma((smallBytes / 1024).toStringAsFixed(1))} КБ';
    expect(smallLabel, contains(','));
    expect(
      find.descendant(of: key('data-size'), matching: find.text(smallLabel)),
      findsOneWidget,
    );

    final large = sample();
    final largeBytes = dataSizeBytes(large);
    expect(largeBytes, greaterThan(smallBytes));
    await pumpPage(t, large);
    final largeLabel = '${comma((largeBytes / 1024).toStringAsFixed(1))} КБ';
    expect(largeLabel, isNot(smallLabel));
    expect(
      find.descendant(of: key('data-size'), matching: find.text(largeLabel)),
      findsOneWidget,
    );
  });

  testWidgets(
    'English data center covers kilobytes, plurals and dialog counts',
    (t) async {
      systemLanguage = () => 'en';
      english = true;
      addTearDown(() {
        systemLanguage = () => 'ru';
        english = false;
      });
      final j = sample();
      final bytes = dataSizeBytes(j);
      expect(bytes, greaterThanOrEqualTo(1024));
      await pumpPage(t, j);
      final sizeLabel = '${comma((bytes / 1024).toStringAsFixed(1))} KB';
      expect(
        find.descendant(of: key('data-size'), matching: find.text(sizeLabel)),
        findsOneWidget,
      );
      expect(leftovers(t), isEmpty);

      await tap(t, key('data-period-all'));
      for (final kind in DataKind.values) {
        await tap(t, key('data-kind-${kind.name}'));
      }
      expect(find.text('38 entries'), findsWidgets);
      expect(leftovers(t), isEmpty);

      await tap(t, key('data-delete'));
      expect(find.text('Delete selected data?'), findsOneWidget);
      expect(leftovers(t), isEmpty);
      await tap(t, key('data-confirm'));
      expect(find.text('Deletion complete'), findsOneWidget);
      expect(find.text('38 entries'), findsWidgets);
      expect(leftovers(t), isEmpty);
      await tap(t, key('data-undo'));
      expect(find.text('Data restored'), findsOneWidget);
      expect(leftovers(t), isEmpty);
    },
  );
}
