import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

const cycleFileLimit = 8 * 1024 * 1024;
Future<String?> pickSummary({bool history = false, bool cycles = false}) async {
  final limit = cycles
      ? cycleFileLimit
      : history
      ? 1048576
      : 16384;
  final files = await FilePicker.pickFiles(
    type: FileType.custom,
    allowedExtensions: history || cycles ? ['json', 'csv'] : ['json'],
  );
  if (files.isEmpty) return null;
  final f = files.single;
  final size = await f.length();
  if (size == null || size < 1 || size > limit) throw const FormatException();
  final bytes = await f.readAsBytes();
  if (bytes.length > limit) throw const FormatException();
  return utf8.decode(bytes);
}

Future<void> shareTextFile(
  String value,
  String name, {
  String mime = 'application/json',
}) async {
  final data = XFile.fromData(utf8.encode(value), mimeType: mime, name: name);
  await SharePlus.instance.share(
    ShareParams(files: [data], fileNameOverrides: [name]),
  );
}
