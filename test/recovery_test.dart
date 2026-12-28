import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/lang.dart' hide Text;
import 'package:nearher/main.dart';
import 'package:nearher/recovery.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/types.dart';

import 'english_test.dart' show leftovers;

void main() {
  final today = civil(DateTime.now());
  Journal sample() {
    final j = Journal()..partner = false;
    for (final offset in [40, 39, 38, 12, 11, 10]) {
      j.days.add(iso(today.subtract(Duration(days: offset))));
    }
    j.record(iso(today), {'mood': 2, 'note': 'kept'});
    j.record(iso(today.subtract(const Duration(days: 1))), {'pain': 1});
    return j;
  }

  String edited(void Function(Map<String, dynamic>) change) {
    final m = sample().json();
    change(m);
    return jsonEncode(m);
  }

  late InMemorySharedPreferencesAsync prefs;
  setUp(() {
    prefs = InMemorySharedPreferencesAsync.empty();
    SharedPreferencesAsyncPlatform.instance = prefs;
  });
  tearDown(() {
    systemLanguage = () => 'ru';
    english = false;
  });
  const options = SharedPreferencesOptions();
  Future<void> put(String key, String value) =>
      prefs.setString(key, value, options);
  Future<String?> get(String key) => prefs.getString(key, options);

  test('A missing setting stops the strict read but not the lenient one', () {
    final data = edited((m) => m.remove('paused'));
    expect(() => Journal.read(data), throwsA(anything));
    final j = Journal.read(data, lenient: true);
    expect(j.paused, isFalse);
    expect(j.days, sample().days);
    expect(j.entries.keys, sample().entries.keys);
    expect(j.skipped, isEmpty);
  });

  test('One broken day is skipped and the rest of the diary stays', () {
    final bad = iso(today.subtract(const Duration(days: 1)));
    final data = edited((m) {
      (m['entries'] as Map)[bad] = {'flow': 'no-such-flow'};
      m['days'] = [...m['days'] as List, 'not-a-date', 7];
      m['theme'] = 'Unknown';
      m['fallback'] = 400;
      m['limit'] = null;
      m['received'] = 'garbage';
    });
    expect(() => Journal.read(data), throwsA(anything));
    final j = Journal.read(data, lenient: true);
    expect(j.skipped, [bad]);
    expect(j.entries.keys, [iso(today)]);
    expect(j.entries[iso(today)]!['note'], 'kept');
    expect(j.days, sample().days);
    expect(j.theme, 'Система');
    expect(j.fallback, 28);
    expect(j.limit, 6);
    expect(j.received, isNull);
    // What was repaired reads strictly again after the next save.
    expect(Journal.read(jsonEncode(j.json())).entries.length, 1);
  });

  test('An unknown format version is never opened leniently', () {
    final data = edited((m) => m['version'] = 2);
    expect(() => Journal.read(data, lenient: true), throwsFormatException);
    expect(() => Journal.read('[]', lenient: true), throwsA(anything));
    expect(() => Journal.read('{', lenient: true), throwsFormatException);
  });

  test('The store falls back step by step and keeps a spare copy', () async {
    final good = jsonEncode(sample().json());
    expect((await LocalStore().open()).$2, LoadSource.fresh);

    await put(LocalStore.key, good);
    expect((await LocalStore().open()).$2, LoadSource.primary);

    await put(LocalStore.key, edited((m) => m.remove('theme')));
    final (repaired, how) = await LocalStore().open();
    expect(how, LoadSource.repaired);
    expect(repaired.entries.length, 2);

    await put(LocalStore.key, '{broken');
    await expectLater(LocalStore().open(), throwsFormatException);
    await put(LocalStore.spare, good);
    final (spare, from) = await LocalStore().open();
    expect(from, LoadSource.spare);
    expect(spare.entries.length, 2);
    expect(await LocalStore().raw(), '{broken');
  });

  test('Saving keeps the previous good diary once per launch', () async {
    final first = sample();
    final store = LocalStore();
    await store.save(first);
    expect(await get(LocalStore.spare), isNull);

    final next = LocalStore();
    final second = sample()..record(iso(today), {'mood': 5});
    await next.save(second);
    expect(await get(LocalStore.spare), jsonEncode(first.json()));
    await next.save(sample()..paused = true);
    expect(await get(LocalStore.spare), jsonEncode(first.json()));

    // A damaged diary never replaces the good spare copy.
    await put(LocalStore.key, '{broken');
    await LocalStore().save(second);
    expect(await get(LocalStore.spare), jsonEncode(first.json()));
    expect(await get(LocalStore.key), jsonEncode(second.json()));
  });

  testWidgets('An unreadable diary offers recovery and changes nothing', (
    t,
  ) async {
    await put(LocalStore.key, '{broken');
    final store = LocalStore();
    await t.pumpWidget(Startup(store, null, LoadSource.fresh));
    await t.pumpAndSettle();
    expect(find.text('Не удалось открыть записи'), findsOneWidget);
    for (final key in ['retry', 'export', 'backup', 'reset']) {
      expect(find.byKey(ValueKey('recovery-$key')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('recovery-continue')), findsNothing);

    await t.tap(find.byKey(const ValueKey('recovery-retry')));
    await t.pumpAndSettle();
    expect(find.text('Записи по-прежнему не открываются.'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('recovery-reset')));
    await t.pumpAndSettle();
    expect(find.text('Начать заново?'), findsOneWidget);
    await t.tap(find.text('Отмена'));
    await t.pumpAndSettle();
    expect(find.byType(RecoveryPage), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('recovery-reset')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('recovery-reset-confirm')));
    await t.pumpAndSettle();
    expect(find.byType(RecoveryPage), findsNothing);
    expect(find.byType(NearHerApp), findsOneWidget);
    expect(await get(LocalStore.key), '{broken');
  });

  testWidgets('A partly read diary opens only after the user agrees', (
    t,
  ) async {
    final bad = iso(today.subtract(const Duration(days: 1)));
    await put(
      LocalStore.key,
      edited((m) => (m['entries'] as Map)[bad] = {'flow': 'no-such-flow'}),
    );
    final store = LocalStore();
    final (found, source) = await store.open();
    await t.pumpWidget(Startup(store, found, source));
    await t.pumpAndSettle();
    expect(find.text('Записи открылись не полностью'), findsOneWidget);
    expect(find.textContaining('Не прочитано дней: 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('recovery-reset')), findsNothing);

    await t.tap(find.byKey(const ValueKey('recovery-continue')));
    await t.pumpAndSettle();
    expect(find.byType(NearHerApp), findsOneWidget);
    expect(find.byType(RecoveryPage), findsNothing);
  });

  testWidgets('A clean diary skips recovery', (t) async {
    await t.pumpWidget(Startup(LocalStore(), sample(), LoadSource.primary));
    await t.pumpAndSettle();
    expect(find.byType(RecoveryPage), findsNothing);
    expect(find.byType(NearHerApp), findsOneWidget);
  });

  testWidgets('Recovery reads in English when the system is not Russian', (
    t,
  ) async {
    systemLanguage = () => 'en';
    await put(LocalStore.key, '{broken');
    await put(LocalStore.spare, jsonEncode(sample().json()));
    final store = LocalStore();
    final (found, source) = await store.open();
    await t.pumpWidget(Startup(store, found, source));
    await t.pumpAndSettle();
    expect(find.text('An earlier copy of the records was opened'), findsOne);
    expect(leftovers(t), isEmpty);
  });
}
