import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/daily.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/main.dart';
import 'package:nearher/transfer.dart';

void main() {
  const channel = MethodChannel('nearher/day');
  final today = civil(DateTime.now());

  for (final granted in [true, false]) {
    testWidgets('Period reminder asks permission first: $granted', (t) async {
      var lead = -1;
      var allowed = false;
      final calls = <String>[];
      final bus = t.binding.defaultBinaryMessenger;
      bus.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'read':
            return {'minute': -1, 'allowed': allowed, 'lead': lead};
          case 'permission':
            return allowed = granted;
          case 'lead':
            lead = call.arguments as int;
            return null;
          default:
            throw StateError(call.method);
        }
      });
      addTearDown(() => bus.setMockMethodCallHandler(channel, null));
      await t.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: DailyTile(forecast: true, paused: true)),
        ),
      );
      await t.pumpAndSettle();
      expect(find.textContaining('за 1–3 дня до прогноза'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('period-reminder')));
      await t.pumpAndSettle();
      if (!granted) {
        expect(lead, -1);
        expect(calls, ['read', 'permission']);
        expect(find.textContaining('запрещены'), findsOneWidget);
        return;
      }
      expect(lead, 2);
      expect(find.textContaining('Около 09:00'), findsOneWidget);
      expect(find.textContaining('Прогнозы приостановлены'), findsOneWidget);
      await t.tap(find.text('За 3 дня'));
      await t.pumpAndSettle();
      expect(lead, 3);
      await t.tap(find.text('В день прогноза'));
      await t.pumpAndSettle();
      expect(lead, 0);
      expect(
        t
            .widget<SwitchListTile>(
              find.byKey(const ValueKey('period-reminder')),
            )
            .value,
        isTrue,
      );
      expect(find.textContaining('Прогнозы приостановлены'), findsOneWidget);
      await t.tap(find.text('За 3 дня'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('period-reminder')));
      await t.pumpAndSettle();
      expect(lead, -1);
      expect(find.text('За 3 дня'), findsNothing);
      expect(calls.where((c) => c == 'permission').length, 1);
    });
  }

  testWidgets('Partner role has no period reminder; old platform reply works', (
    t,
  ) async {
    final bus = t.binding.defaultBinaryMessenger;
    bus.setMockMethodCallHandler(
      channel,
      (call) async => {'minute': 65, 'allowed': true},
    );
    addTearDown(() => bus.setMockMethodCallHandler(channel, null));
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: DailyTile())));
    await t.pumpAndSettle();
    expect(find.text('Минута для себя'), findsOneWidget);
    expect(find.byKey(const ValueKey('period-reminder')), findsNothing);
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: DailyTile(key: ValueKey('owner'), forecast: true)),
      ),
    );
    await t.pumpAndSettle();
    expect(
      t
          .widget<SwitchListTile>(find.byKey(const ValueKey('period-reminder')))
          .value,
      isFalse,
    );
  });

  testWidgets('Only forecast dates reach Android, and only for the owner', (
    t,
  ) async {
    final sent = <Object?>[];
    final bus = t.binding.defaultBinaryMessenger;
    bus.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'forecast') sent.add(call.arguments);
      return null;
    });
    addTearDown(() => bus.setMockMethodCallHandler(channel, null));
    final j = Journal()..partner = false;
    for (final offset in [40, 39, 38, 12, 11, 10]) {
      j.days.add(iso(today.subtract(Duration(days: offset))));
    }
    j.record(iso(today), {'mood': 2, 'note': 'private'});
    await t.pumpWidget(NearHerApp(j, (_) async {}));
    await t.pumpAndSettle();
    String upcoming() => j.rhythm(today).upcoming().map(iso).join(',');
    final first = upcoming();
    expect(sent, [first]);
    expect(first, startsWith(iso(j.rhythm(today).next!)));
    expect(
      first,
      matches(RegExp(r'^\d{4}-\d{2}-\d{2}(,\d{4}-\d{2}-\d{2}){5}$')),
    );
    await t.ensureVisible(find.text('Отметить день месячных'));
    await t.tap(find.text('Отметить день месячных'));
    await t.pumpAndSettle();
    expect(sent.length, 2);
    expect(sent.last, upcoming());
    expect(sent.last, isNot(first));
    expect(sent.join(), isNot(contains('private')));

    sent.clear();
    final paused = Journal()
      ..partner = false
      ..paused = true
      ..days.addAll(j.days);
    await t.pumpWidget(
      NearHerApp(paused, (_) async {}, key: const ValueKey('paused')),
    );
    await t.pumpAndSettle();
    expect(sent, [null]);

    sent.clear();
    final partner = Journal()..partner = true;
    await t.pumpWidget(
      NearHerApp(partner, (_) async {}, key: const ValueKey('partner')),
    );
    await t.pumpAndSettle();
    expect(sent, [null]);

    sent.clear();
    await t.pumpWidget(
      NearHerApp(
        Journal()
          ..partner = false
          ..days.addAll(j.days),
        (_) async => fail('demo saved'),
        key: const ValueKey('demo'),
        onDemoExit: () {},
      ),
    );
    await t.pumpAndSettle();
    expect(sent, isEmpty);
  });

  test(
    'Drip CSV: bleeding 1-3 become period days, spotting and excluded do not',
    () {
      const csv =
          'date,temperature.value,temperature.exclude,bleeding.value,bleeding.exclude,note.value\n'
          '2026-03-05,36.6,false,,,\n'
          '2026-03-04,,,1,false,private\n'
          '2026-03-03,36.5,false,3,false,\n'
          '2026-03-02,,,2,false,\n'
          '2026-03-01,,,0,false,\n'
          '2026-02-03,,,2,true,\n'
          '2026-02-02,,,7,false,\n'
          '2026-02-01,,,2,false,\n';
      final j = Journal();
      final p = CycleImport(csv, j, DateTime.utc(2026, 12, 25));
      expect(p.source.format, 'Drip CSV');
      expect(p.additions, {
        '2026-02-01',
        '2026-03-02',
        '2026-03-03',
        '2026-03-04',
      });
      expect(p.groups.length, 2);
      expect(p.source.ignored, 3);
      expect(p.source.invalid, 1);
      expect(p.source.intensities, {
        '2026-02-01': 'medium',
        '2026-03-02': 'medium',
        '2026-03-03': 'heavy',
        '2026-03-04': 'light',
      });
      expect(j.days, isEmpty);
      expect(j.entries, isEmpty);
    },
  );
  const drip =
      'date,temperature.value,temperature.exclude,bleeding.value,bleeding.exclude\n'
      '2026-03-06,41.2,false,,\n'
      '2026-03-05,36.64,false,,\n'
      '2026-03-04,36.5,true,,\n'
      '2026-03-03,36.4,false,2,false\n'
      '2026-03-02,,,2,false\n'
      '2027-03-02,36.6,false,,\n';

  test('Drip temperature fills only empty diary fields and is opt-in', () {
    final j = Journal()
      ..record('2026-03-03', {'temperature': 37.1, 'note': 'mine'})
      ..record('2026-03-05', {'mood': 3});
    final p = CycleImport(drip, j, DateTime.utc(2026, 12, 25));
    expect(p.source.temperatures, {'2026-03-05': 36.64, '2026-03-03': 36.4});
    expect(p.source.invalid, 0);
    expect(p.availableTemperatures(j), {'2026-03-05': 36.64});
    expect(p.applySelection(j, p.additions, {}), 0);
    expect(j.entries['2026-03-05'], {'mood': 3});
    expect(
      p.applyTemperatures(j, {'2026-03-05': 36.64, '2026-03-03': 36.4}),
      1,
    );
    expect(j.entries['2026-03-05'], {'mood': 3, 'temperature': 36.64});
    expect(j.entries['2026-03-03'], {'temperature': 37.1, 'note': 'mine'});
    final only = CycleImport(
      'date,temperature.value,bleeding.value\n2026-03-05,36.6,\n',
      Journal(),
      DateTime.utc(2026, 12, 25),
    );
    expect(only.groups, isEmpty);
    expect(only.source.temperatures.length, 1);
    expect(
      () => CycleImport(
        'date,temperature.value,bleeding.value\n2026-03-05,,\n',
        Journal(),
        DateTime.utc(2026, 12, 25),
      ),
      throwsFormatException,
    );
  });

  testWidgets('Import screen offers temperature as a separate switch', (
    t,
  ) async {
    final j = Journal();
    var saves = 0;
    await t.pumpWidget(
      MaterialApp(
        home: TransferPage(j, (f) {
          f();
          saves++;
        }, pick: () async => drip),
      ),
    );
    await t.tap(find.text('Выбрать файл'));
    await t.pumpAndSettle();
    final toggle = find.byKey(const ValueKey('import-temperature'));
    await t.ensureVisible(toggle);
    await t.pumpAndSettle();
    expect(t.widget<SwitchListTile>(toggle).value, isFalse);
    expect(find.textContaining('Дней с измерением: 2'), findsOneWidget);
    await t.tap(toggle);
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Добавить даты и отметки'));
    await t.pumpAndSettle();
    await t.tap(find.text('Добавить даты и отметки'));
    await t.pumpAndSettle();
    expect(saves, 1);
    expect(j.days, {'2026-03-02', '2026-03-03'});
    expect(j.entries['2026-03-05'], {'temperature': 36.64});
    expect(j.entries['2026-03-03'], {'temperature': 36.4});
    expect(find.textContaining('Измерений температуры: 2'), findsOneWidget);
  });
  test('Forecast dates run several cycles ahead by the average length', () {
    Rhythm rhythm(List<int> offsets, {bool paused = false}) => Rhythm(
      [for (final o in offsets) iso(today.subtract(Duration(days: o)))],
      today,
      paused: paused,
    );
    final r = rhythm([66, 65, 38, 37, 10, 9]);
    expect(r.average, 28);
    final dates = r.upcoming();
    expect(dates.length, 6);
    expect(dates.first, r.next);
    for (var i = 1; i < dates.length; i++) {
      expect(dates[i].difference(dates[i - 1]).inDays, 28);
    }
    expect(r.upcoming(2).length, 2);
    expect(rhythm([]).upcoming(), isEmpty);
    expect(rhythm([66, 65, 38, 37, 10, 9], paused: true).upcoming(), isEmpty);
  });
  testWidgets('The device lock setting reaches Android as a screen shield', (
    t,
  ) async {
    final sent = <Object?>[];
    final bus = t.binding.defaultBinaryMessenger;
    bus.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'shield') sent.add(call.arguments);
      return null;
    });
    addTearDown(() => bus.setMockMethodCallHandler(channel, null));
    await t.pumpWidget(NearHerApp(Journal()..partner = false, (_) async {}));
    await t.pumpAndSettle();
    expect(sent, [false]);

    sent.clear();
    await t.pumpWidget(
      NearHerApp(
        Journal()
          ..partner = false
          ..deviceLock = true,
        (_) async {},
        key: const ValueKey('locked'),
      ),
    );
    await t.pump();
    expect(sent, [true]);

    sent.clear();
    await t.pumpWidget(
      NearHerApp(
        Journal()
          ..partner = false
          ..deviceLock = true,
        (_) async => fail('demo saved'),
        key: const ValueKey('demo-locked'),
        onDemoExit: () {},
      ),
    );
    await t.pump();
    expect(sent, isEmpty);
  });
}
