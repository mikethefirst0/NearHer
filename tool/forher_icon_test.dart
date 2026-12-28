import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:nearher/forher_art.dart';

void main() {
  test('Render launcher artwork from the in-app preview', () async {
    Future<void> raster(String path, int n, bool adaptive) async {
      final recorder = ui.PictureRecorder();
      ForHerArt(adaptive: adaptive)
          .paint(ui.Canvas(recorder), ui.Size.square(n.toDouble()));
      final image = await recorder.endRecording().toImage(n, n);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
      image.dispose();
    }

    for (final e in {
      'mdpi': 1.0,
      'hdpi': 1.5,
      'xhdpi': 2.0,
      'xxhdpi': 3.0,
      'xxxhdpi': 4.0,
    }.entries) {
      final base = 'android/app/src/preview/res/mipmap-${e.key}';
      await raster('$base/forher.png', (48 * e.value).round(), false);
      await raster('$base/forher_face.png', (108 * e.value).round(), true);
    }
    await raster('build/ForHer-icon.png', 432, false);
  });
}
