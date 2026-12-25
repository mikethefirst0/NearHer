import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearher/journal.dart';
import 'package:nearher/main.dart';
import 'package:nearher/cycle.dart';
import 'package:nearher/style.dart';
import 'package:nearher/sync.dart';
import 'package:nearher/sync_page.dart';
import 'package:nearher/trends.dart';

void main() {
  testWidgets('Synthetic device captures', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.runAsync(() async {
      final font = FontLoader('Roboto')
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File('${Platform.environment['SystemRoot']}/Fonts/segoeui.ttf')
                  .readAsBytesSync(),
            ),
          ),
        );
      await font.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf')
                  .readAsBytesSync(),
            ),
          ),
        );
      await icons.load();
    });
    final key = GlobalKey();
    final j = Journal()
      ..example(civil(DateTime.now()))
      ..partner = false;
    await tester.pumpWidget(
      RepaintBoundary(key: key, child: NearHerApp(j, (_) async {})),
    );
    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final img = await boundary.toImage();
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('build/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        img.dispose();
      });
    }

    await capture('today');
    await tester.scrollUntilVisible(
      find.text('Дневник за ${pretty(civil(DateTime.now()))}'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_note_rounded));
    await capture('entry');
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Анализ'));
    await capture('stats');
    await tester.tap(find.text('Календарь').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('План поездки'));
    await capture('trip');
    final sync = PairSync(() => j, (_) async {});
    addTearDown(sync.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: ConnectionPage(sync, false),
          theme: palette(false, 'Роза', false),
        ),
      ),
    );
    await capture('connect');
    final day = DateTime.utc(2026, 12, 25);
    final sample = Journal();
    for (var i = 0; i < 60; i++) {
      sample.record(iso(day.subtract(Duration(days: i))), {
        if (i % 5 != 0) 'pain': i % (i < 30 ? 6 : 3) == 0 ? 4 : 2,
        if (i % 4 != 0) 'mood': i % (i < 30 ? 3 : 5) == 0 ? 2 : 4,
      });
    }
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: palette(false, 'Роза', false),
          home: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [Trends(sample, day, change: (f) => f())],
            ),
          ),
        ),
      ),
    );
    await capture('compare');
  }, skip: !Platform.isWindows || !const bool.fromEnvironment('CAPTURE'));
}
