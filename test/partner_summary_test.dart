import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/sync.dart';
import 'package:nearher/sync_page.dart';
import 'package:nearher/pair.dart';
import 'package:nearher/partner_summary.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  final now = DateTime.utc(2026, 12, 25, 12);
  final key = iso(now.toLocal());
  final preview = find.byKey(const ValueKey('preview-summary'));
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets(
    'Manual preview isolates unselected fields, closes without sharing and tracks edits',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: SharePage(
            Rhythm([key], civil(now.toLocal())),
            'low_energy',
            requests: const {'walk', 'silence'},
          ),
        ),
      );
      expect(t.widget<OutlinedButton>(preview).onPressed, isNull);
      await tap(t, find.text('Мало сил'));
      await tap(t, preview);
      final first = t.widget<SharedSummary>(find.byType(SharedSummary)).data;
      expect(first.status, 'low_energy');
      expect(first.phase, isNull);
      expect(first.requests, isEmpty);
      expect(first.start, isNull);
      expect(find.byType(QrImageView), findsNothing);
      await tap(t, find.text('Вернуться к выбору'));
      await tap(t, find.text('Мало сил'));
      await tap(t, find.text('Как помочь'));
      await tap(t, preview);
      final next = t.widget<SharedSummary>(find.byType(SharedSummary)).data;
      expect(next.status, isNull);
      expect(next.requests, ['walk', 'silence']);
      expect(next.phase, isNull);
    },
  );
  testWidgets(
    'Automatic preview does not require consent, does not connect and excludes private entries',
    (t) async {
      final j = Journal()
        ..partner = false
        ..days.add(key)
        ..record(key, {
          'note': 'SECRET',
          'sleepMinutes': 427,
          'tags': ['SECRET'],
        });
      final s = PairSync(() => j, (_) async {
        fail('unexpected import');
      }, clock: () => now);
      addTearDown(s.dispose);
      await t.pumpWidget(MaterialApp(home: ConnectionPage(s, false)));
      await tap(t, find.text('Самочувствие сегодня'));
      await tap(t, preview);
      expect(find.textContaining('Пустая сводка'), findsOneWidget);
      expect(find.byType(SharedSummary), findsNothing);
      await tap(t, find.byTooltip('Закрыть'));
      await tap(t, find.text('Фаза цикла'));
      await tap(t, preview);
      expect(find.textContaining('Заполнено полей: 1 из 2'), findsOneWidget);
      expect(find.textContaining('SECRET'), findsNothing);
      expect(
        t.widget<SharedSummary>(find.byType(SharedSummary)).data.phase,
        'menstrual',
      );
      expect(s.connected, false);
      expect(s.history, isEmpty);
      await tap(t, find.byTooltip('Закрыть'));
      expect(
        t.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    },
  );
  test('Day rollover drops expired requests and mood but not permissions', () {
    final j = Journal()
      ..partner = false
      ..requestDay = key
      ..requests.add('walk');
    j.feelings[key] = 'low_energy';
    final fields = {'dayStatus', 'careChecklist'};
    expect(outbound(j, fields, now), isNotNull);
    expect(outbound(j, fields, now.add(const Duration(days: 1))), isNull);
    expect(fields.length, 2);
  });
}
