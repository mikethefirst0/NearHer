import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/main.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/pair.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/snapshot.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  testWidgets('Role switch returns to home and hides private marks', (
    tester,
  ) async {
    final j = Journal()..partner = false;
    await tester.pumpWidget(NearHerApp(j, (_) async {}));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Настройки'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Перейти в режим партнёра'));
    await tester.pumpAndSettle();
    expect(j.partner, isTrue);
    expect(find.text('Календарь'), findsNothing);
    expect(find.text('Получить сводку'), findsOneWidget);
  });
  testWidgets('QR hidden by default, only selected phase leaves the phone', (
    tester,
  ) async {
    final now = DateTime.utc(2026, 12, 25);
    await tester.pumpWidget(
      MaterialApp(home: SharePage(Rhythm([iso(now)], now), 'low_energy')),
    );
    expect(find.byType(QrImageView), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await tester.tap(find.text('Менструация'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Показать QR-код'));
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsOneWidget);
    await tester.tap(find.text('Скрыть код'));
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView), findsNothing);
  });
  testWidgets('Receive pasted QR and persist validated snapshot', (
    tester,
  ) async {
    final j = Journal()..partner = true;
    final now = DateTime.utc(2026, 12, 25);
    final raw = Snapshot.make(Rhythm([iso(now)], now), 'low_energy', {
      'dayStatus',
    }, now);
    await tester.pumpWidget(NearHerApp(j, (_) async {}));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Получить сводку'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      frames(raw, size: 50).reversed.join('\n'),
    );
    await tester.tap(find.text('Прочитать'));
    await tester.pumpAndSettle();
    expect(j.received, raw);
    expect(find.text('Мало сил'), findsOneWidget);
  });
  for (final theme in ['Роза', 'Океан', 'Система', 'Тёмная', 'AMOLED']) {
    testWidgets('Demo navigation / $theme', (tester) async {
      final j = Journal()..theme = theme;
      await tester.pumpWidget(NearHerApp(j, (_) async {}));
      await tester.tap(find.text('Посмотреть на примере'));
      await tester.pumpAndSettle();
      expect(find.text('18'), findsWidgets);
      for (final tab in ['Календарь', 'Анализ', 'Пара', 'Сегодня']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });
  }
}
