import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/envelope.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/pair.dart';
import 'package:nearher/qr_camera.dart';
import 'package:nearher/care.dart';
import 'package:nearher/snapshot.dart';
import 'package:nearher/sync.dart';
import 'package:nearher/sync_page.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  final day = DateTime.utc(2026, 12, 25);
  final rhythm = Rhythm([iso(day)], day);
  final raw = Snapshot.make(rhythm, 'low_energy', {
    'phase',
    'dayStatus',
    'nextPeriodWindow',
  }, day);
  final parts = frames(raw, size: 55);
  test('Camera distinguishes duplicates from ambiguous scans', () {
    expect(distinctQr([null, ' ', parts.first, parts.first]), {parts.first});
    expect(distinctQr([parts.first, parts.last]).length, 2);
  });
  test('Advice expires at local midnight', () {
    final snapshot = Snapshot.parse(raw);
    final stamp = DateTime.parse(snapshot.published).toLocal();
    expect(snapshot.isForDay(stamp), isTrue);
    expect(
      snapshot.isForDay(DateTime(stamp.year, stamp.month, stamp.day + 1)),
      isFalse,
    );
  });
  for (final partner in [true, false]) {
    testWidgets('Role-specific optional PMS guide partner=$partner', (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Guide('unknown', partner: partner),
            ),
          ),
        ),
      );
      await t.ensureVisible(find.text('Если есть симптомы ПМС'));
      await t.pumpAndSettle();
      await t.tap(find.text('Если есть симптомы ПМС'));
      await t.pumpAndSettle();
      expect(
        find.textContaining(partner ? prompts['pms']!.$2 : prompts['pms']!.$1),
        findsOneWidget,
      );
      expect(
        find.textContaining(partner ? prompts['pms']!.$1 : prompts['pms']!.$2),
        findsNothing,
      );
    });
  }
  test('Assembly tracks unique missing frames; rejects conflicting and oversized chunks atomically', () {
    final state = Assembly()
      ..add(parts.first)
      ..add(parts.first);
    expect(state.parts.length, 1);
    expect(state.missing.first, 2);
    expect(() => state.add('${parts.first}x'), throwsFormatException);
    final copy = state.copy()..add(parts[1]);
    expect(copy.parts.length, 2);
    expect(state.parts.length, 1);
    final limit = Assembly();
    for (int i = 1; i <= 8; i++) {
      limit.add('cpair-qr:v1:$i/9:${"x" * 2048}');
    }
    expect(() => limit.add('cpair-qr:v1:9/9:x'), throwsFormatException);
    expect(limit.missing, [9]);
  });
  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> paste(WidgetTester t, String value) async {
    await t.enterText(find.byType(TextField), value);
    await tap(t, find.text('Прочитать'));
  }

  testWidgets('Invalid scan preserves earlier frames and reset clears input', (
    t,
  ) async {
    await t.pumpWidget(const MaterialApp(home: Receive()));
    await paste(t, parts.first);
    await paste(t, await newCode());
    expect(find.textContaining('Чтобы сменить код'), findsOneWidget);
    expect(find.textContaining('Получено: 1 из'), findsOneWidget);
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    await paste(t, '${parts[1]}\nbad');
    expect(find.textContaining('Собранные кадры сохранены'), findsOneWidget);
    expect(find.textContaining('Остались кадры: 2'), findsOneWidget);
    await tap(t, find.text('Начать заново'));
    expect(find.textContaining('Получено:'), findsNothing);
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });
  testWidgets('Photo result and pasted frames can complete one transfer', (
    t,
  ) async {
    String? result;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await Navigator.push<String>(
                  c,
                  MaterialPageRoute(
                    builder: (_) => Receive(photo: () async => parts.last),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tap(t, find.text('Open'));
    await tap(t, find.text('QR из изображения'));
    expect(find.textContaining('Получено: 1 из'), findsOneWidget);
    await paste(t, parts.take(parts.length - 1).join('\r\n'));
    expect(result, raw);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
  testWidgets('Switching frames pauses animation and background hides the QR', (
    t,
  ) async {
    await t.pumpWidget(MaterialApp(home: SharePage(rhythm, 'low_energy')));
    for (final label in [
      'Менструация',
      'Мало сил',
      'Следующая менструация',
      'Показать QR-код',
    ]) {
      await tap(t, find.text(label));
    }
    await tap(t, find.byTooltip('Следующий кадр'));
    expect(find.byTooltip('Воспроизвести'), findsOneWidget);
    await t.pump(const Duration(seconds: 2));
    expect(find.textContaining('Кадр 2 из'), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump();
    expect(find.byType(QrImageView), findsNothing);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.byType(QrImageView), findsNothing);
  });
  testWidgets(
    'Protected transfer accepts a separate key, duplicates and reversed frames',
    (t) async {
      final code = await newCode();
      final wire = await protect(raw, code);
      final chunks = frames(wire);
      expect(chunks.length, greaterThan(1));
      String? result;
      t.view.physicalSize = const Size(390, 1200);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (ctx) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await Navigator.push<String>(
                    ctx,
                    MaterialPageRoute(builder: (_) => const Receive()),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tap(t, find.text('Open'));
      await paste(t, chunks.join('\n'));
      expect(result, isNull);
      expect(
        find.textContaining('Сначала отсканируйте код пары'),
        findsOneWidget,
      );
      await paste(t, code);
      expect(find.textContaining(codeLabel(code)), findsOneWidget);
      await paste(t, chunks.last);
      await paste(t, chunks.last);
      expect(find.textContaining('Получено: 1 из'), findsOneWidget);
      await paste(t, chunks.reversed.skip(1).join('\n'));
      expect(result, raw);
    },
  );
  testWidgets(
    'Pair image displays only identifier and new code revokes consent',
    (t) async {
      final j = Journal()..partner = true;
      final sync = PairSync(() => j, (_) async {});
      addTearDown(sync.dispose);
      t.view.physicalSize = const Size(400, 1350);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.view.resetPhysicalSize);
      final code = await newCode();
      await t.pumpWidget(
        MaterialApp(home: ConnectionPage(sync, true, photo: () async => code)),
      );
      await tap(t, find.text('QR из изображения'));
      expect(find.textContaining(codeLabel(code)), findsOneWidget);
      expect(t.widget<TextField>(find.byType(TextField)).obscureText, true);
      await tap(t, find.text('Разрешаю автоматическое получение'));
      expect(
        t.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );
      await t.enterText(find.byType(TextField), await newCode());
      await t.pumpAndSettle();
      expect(
        t.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      expect(sync.connected, false);
      await tap(t, find.byTooltip('Очистить код пары'));
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(find.textContaining('Сверьте на обоих'), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.android),
  );
}
