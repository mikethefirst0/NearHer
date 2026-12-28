import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/snapshot.dart';
import 'package:nearher/support_data.dart';
import 'package:nearher/support_ui.dart';
import 'package:nearher/sync.dart';
import 'package:nearher/backup.dart';

void main() {
  final now = DateTime(2026, 12, 25, 12);
  final day = civil(now);
  final tomorrow = day.add(const Duration(days: 1));
  test('Unique card IDs, role and daily rotation', () {
    expect(supportCatalog.length, 51);
    expect(
      supportCatalog.map((e) => e.id).toSet().length,
      supportCatalog.length,
    );
    expect(
      supportCatalog.map((e) => e.body).toSet().length,
      supportCatalog.length,
    );
    expect(supportCatalog.where((e) => e.partner).length, 25);
    final owner = ideasForDay(day, partner: false, hidden: {});
    expect(
      owner.every((e) => !e.partner && e.phases.isEmpty && !e.window),
      true,
    );
    expect(ideasForDay(day, partner: false, hidden: {}), owner);
    expect(
      ideasForDay(tomorrow, partner: false, hidden: {}).first,
      isNot(owner.first),
    );
    expect(
      ideasForDay(day, partner: false, hidden: {owner.first.id}),
      isNot(contains(owner.first)),
    );
    expect(
      ideasForDay(day, partner: false, hidden: owner.map((e) => e.id).toSet()),
      isEmpty,
    );
  });
  test('Partner personalization needs a current, explicitly shared field', () {
    final r = Rhythm([iso(now)], day);
    final shared = Snapshot.parse(
      Snapshot.make(r, null, {'phase', 'nextPeriodWindow'}, now),
    );
    final today = ideasForDay(day, partner: true, hidden: {}, shared: shared);
    expect(today.every((e) => e.partner), true);
    expect(today.any((e) => e.window), true);
    expect(today.any((e) => e.phases.contains('menstrual')), true);
    for (final snapshot in [null, shared]) {
      final stale = ideasForDay(
        tomorrow,
        partner: true,
        hidden: {},
        phase: 'menstrual',
        window: true,
        shared: snapshot,
      );
      expect(stale.every((e) => !e.window && e.phases.isEmpty), true);
    }
  });
  test('Legacy defaults, duplicate normalization and invalid hidden IDs', () {
    final data = Journal().json()
      ..remove('ownerIdeas')
      ..remove('warmNotes')
      ..remove('partnerIdeas');
    data['notes'] = [' First ', 'FIRST', '', null, 34, 'Second'];
    data['hiddenIdeas'] = [
      null,
      'unknown',
      'owner-small-joy',
      'owner-small-joy',
    ];
    final j = Journal.read(jsonEncode(data));
    expect(j.notes, ['First', 'Second']);
    expect(j.hiddenIdeas, {'owner-small-joy'});
    expect(j.ownerIdeas && j.partnerIdeas && j.warmNotes, true);
  });
  test(
    'Local settings survive backup, never enter outbound snapshot',
    () async {
      final j = Journal()
        ..partner = false
        ..ownerIdeas = false
        ..warmNotes = false
        ..notes.add('private phrase')
        ..hiddenIdeas.add('owner-small-joy');
      j.feelings[iso(now)] = 'low_energy';
      final raw = outbound(j, {'dayStatus'}, now)!;
      expect(raw, isNot(contains('private phrase')));
      expect(raw, isNot(contains('owner-small-joy')));
      final code = await backupCode();
      final restored = await unsealJournal(await sealJournal(j, code), code);
      expect(restored.notes, j.notes);
      expect(restored.hiddenIdeas, j.hiddenIdeas);
      expect(restored.ownerIdeas || restored.warmNotes, false);
      expect(restored.partnerIdeas, true);
    },
  );
  Future<void> tap(WidgetTester t, Finder finder) async {
    await t.ensureVisible(finder);
    await t.pumpAndSettle();
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  testWidgets('Rotate, hide, restore via undo', (t) async {
    final hidden = <String>{};
    final list = ideasForDay(day, partner: false, hidden: hidden);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (_, refresh) => SupportDeck(
              ideasForDay(day, partner: false, hidden: hidden),
              (id, hide) => refresh(() {
                if (hide) {
                  hidden.add(id);
                } else {
                  hidden.remove(id);
                }
              }),
            ),
          ),
        ),
      ),
    );
    expect(find.text(list.first.title), findsOneWidget);
    await tap(t, find.text('Другая идея'));
    expect(find.text(list[1].title), findsOneWidget);
    await tap(t, find.byTooltip('Скрыть эту идею'));
    expect(hidden, {list[1].id});
    await tap(t, find.text('Вернуть'));
    expect(hidden, isEmpty);
    expect(find.text(list[1].title), findsOneWidget);
  });
  testWidgets(
    'Partner preferences cannot display owner notes or restore owner cards',
    (t) async {
      final j = Journal()
        ..partner = true
        ..notes.add('private')
        ..hiddenIdeas.addAll(['owner-small-joy', 'partner-no-fixing']);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: SupportOptions(j, (f) => f())),
          ),
        ),
      );
      await tap(t, find.text('Карточки поддержки'));
      expect(find.text('private'), findsNothing);
      await tap(t, find.text('Показывать идеи на сегодня'));
      expect(j.partnerIdeas, false);
      expect(j.ownerIdeas, true);
      await tap(t, find.text('Скрытые идеи · 1'));
      await tap(t, find.byTooltip('Вернуть идею'));
      expect(j.hiddenIdeas, {'owner-small-joy'});
    },
  );
  testWidgets('Edit a private phrase, reject duplicates, cancel deletion', (
    t,
  ) async {
    final j = Journal()
      ..partner = false
      ..notes.addAll(['Пауза', 'Отдых']);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: SupportOptions(j, (f) => f())),
        ),
      ),
    );
    await tap(t, find.text('Карточки поддержки'));
    await tap(t, find.text('Пауза'));
    await t.enterText(find.byType(TextFormField), ' отдых ');
    await tap(t, find.text('Сохранить'));
    expect(find.text('Такая фраза уже есть'), findsOneWidget);
    await t.enterText(find.byType(TextFormField), 'Минутка тишины');
    await tap(t, find.text('Сохранить'));
    expect(j.notes.first, 'Минутка тишины');
    await tap(t, find.byTooltip('Убрать фразу').first);
    await tap(t, find.text('Отмена'));
    expect(j.notes.length, 2);
  });
}
