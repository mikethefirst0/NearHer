import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/care_collection.dart';
import 'package:nearher/idea_library.dart';
import 'package:nearher/care.dart';
import 'package:nearher/intimacy.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/main.dart';
import 'package:nearher/sync.dart';
import 'package:nearher/backup.dart';

void main() {
  Finder k(String id) => find.byKey(ValueKey(id));
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  test(
    'Unique ideas, optional progress, repeats and undo never relock cards',
    () {
      expect(pairIdeas.length, 18);
      expect(pairIdeas.map((i) => i.id).toSet().length, 18);
      expect(pairIdeas.map((i) => i.action).toSet().length, 18);
      final b = CareCollection();
      void toggle(int i) =>
          b.toggle(pairIdeas[i].id, favorite: false, practiceCount: 0);
      expect(b.count, 6);
      toggle(15);
      expect(b.count, 6);
      toggle(0);
      expect(b.count, 8);
      toggle(0);
      expect(b.count, 8);
      toggle(0);
      expect(b.count, 8);
      for (int i = 1; i < 8; i++) {
        toggle(i);
      }
      expect(b.count, 18);
      expect(b.visible.length, 18);
    },
  );
  test('Past practice, breaks, resets, role isolation and invalid entries', () {
    final j = Journal()..partner = true;
    j.practice.addAll(['2026-01-01:0', '2026-01-01:2', '2026-12-25:1']);
    j.chapters.add('1');
    final legacy = j.json()
      ..remove('partnerCollection')
      ..remove('ownerCollection');
    final r = Journal.read(jsonEncode(legacy));
    expect(r.collection.count, 12);
    r.updateCare(() {
      r.practice.clear();
      r.chapters.clear();
    });
    expect(r.collection.count, 12);
    r.partner = false;
    expect(r.collection.count, 6);
    final malformed = r.json()
      ..['ownerCollection'] = {
        'saved': ['listen', 'fake', 2],
        'earned': -1,
        'free': 'true',
      };
    final restored = Journal.read(jsonEncode(malformed));
    expect(restored.collection.saved, {'listen'});
    expect(restored.collection.count, 6);
    expect(restored.partnerCollection.count, 12);
  });
  test(
    'Local collection survives backup without changing the wire payload',
    () async {
      final now = DateTime(2026, 12, 25, 12);
      final j = Journal()..partner = false;
      j.feelings[iso(now)] = 'low_energy';
      final before = outbound(j, {'dayStatus'}, now);
      expect(before, isNotNull);
      for (final favorite in [false, true]) {
        j.collection.toggle('listen', favorite: favorite, practiceCount: 0);
      }
      final code = await backupCode();
      final restored = await unsealJournal(await sealJournal(j, code), code);
      expect(restored.collection.count, 8);
      expect(restored.collection.tried, {'listen'});
      expect(restored.collection.saved, {'listen'});
      expect(outbound(restored, {'dayStatus'}, now), before);
    },
  );
  testWidgets(
    'First success opens two cards, favorite filter and open-all work',
    (t) async {
      final j = Journal()..partner = false;
      await t.pumpWidget(MaterialApp(home: IdeaLibrary(j, (f) => f())));
      await tap(t, k('idea-favorite'));
      expect(j.collection.count, 6);
      await tap(t, k('idea-tried'));
      await tap(t, find.text('Открыть'));
      expect(find.text(pairIdeas[6].title), findsOneWidget);
      await tap(t, k('ideas-filter-1'));
      expect(find.text(pairIdeas.first.title), findsOneWidget);
      await t.scrollUntilVisible(
        find.text('Открыть всё без заданий'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(t, find.text('Открыть всё без заданий'));
      expect(Journal.read(jsonEncode(j.json())).collection.count, 18);
    },
  );
  testWidgets('Compact collection with large font and no motion', (t) async {
    t.view.physicalSize = const Size(320, 700);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final j = Journal()..partner = true;
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            textScaler: TextScaler.linear(1.8),
            disableAnimations: true,
          ),
          child: IdeaLibrary(j, (f) => f()),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await t.scrollUntilVisible(
      k('idea-tried'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(t, k('idea-tried'));
    expect(j.collection.count, 8);
    expect(t.takeException(), isNull);
  });
  for (final partner in [true, false]) {
    testWidgets(
      'All intimacy tips available immediately, role-specific and untracked: $partner',
      (t) async {
        final j = Journal()..partner = partner;
        final before = jsonEncode(j.json());
        await t.pumpWidget(
          MaterialApp(home: Scaffold(body: CareHub(j, (f) => f()))),
        );
        await tap(t, k('open-intimacy'));
        await tap(t, find.text(intimateTopics.first.$1));
        expect(
          find.textContaining(
            partner ? intimateTopics.first.$4 : intimateTopics.first.$3,
          ),
          findsOneWidget,
        );
        expect(jsonEncode(j.json()), before);
        j.discreet = true;
        await t.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: Scaffold(body: CareHub(j, (f) => f())),
          ),
        );
        expect(k('open-intimacy'), findsNothing);
        expect(k('open-ideas'), findsOneWidget);
      },
    );
  }
  testWidgets(
    'Partner practice counts at most once per day and awards a real card',
    (t) async {
      final j = Journal()..partner = true;
      await t.pumpWidget(NearHerApp(j, (_) async {}));
      await t.pumpAndSettle();
      await tap(t, find.text('Забота'));
      await tap(t, find.text(practices.first));
      expect(j.collection.count, 8);
      await tap(t, find.text('Открыть'));
      expect(find.text(pairIdeas[6].title), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      await tap(t, find.text(practices[1]));
      expect(j.collection.count, 8);
    },
  );
}
