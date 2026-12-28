import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

Future<String?> pickQrPhoto() async {
  final files = await FilePicker.pickFiles(type: FileType.image);
  if (files.isEmpty) return null;
  final image = files.single;
  const limit = 10 * 1024 * 1024;
  final n = await image.length();
  if (n == null || n <= 0 || n > limit) throw const FormatException();
  Directory? temp;
  final scanner = MobileScannerController(autoStart: false);
  try {
    var path = image.path;
    if (path == null) {
      temp = await Directory.systemTemp.createTemp('nearher-qr-');
      final f = File('${temp.path}/scan.jpg');
      final bytes = await image.readAsBytes();
      if (bytes.length > limit) throw const FormatException();
      await f.writeAsBytes(bytes);
      path = f.path;
    }
    final result = await scanner.analyzeImage(
      path,
      formats: const [BarcodeFormat.qrCode],
    );
    final codes = result?.barcodes
        .map((b) => b.rawValue)
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .toSet();
    if (codes == null || codes.length != 1) throw const FormatException();
    return codes.single;
  } finally {
    try {
      await scanner.dispose();
    } finally {
      if (temp != null) await temp.delete(recursive: true);
    }
  }
}
