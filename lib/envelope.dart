import 'dart:convert';

import 'package:cryptography/cryptography.dart';

import 'snapshot.dart';

final _cipher = AesGcm.with256bits();
String codeLabel(String validated) {
  final id = validated.split(':')[1];
  return '${id.substring(0, 4)} · ${id.substring(4, 8)} · ${id.substring(8)}';
}

final _aad = utf8.encode('cycle-pair-envelope|v1|AES-256-GCM');
String _pack(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');
Future<String> _id(List<int> key) async => _pack(
  (await Sha256().hash([...utf8.encode('cycle-pair-key-id-v1:'), ...key])).bytes
      .take(8)
      .toList(),
);
Future<String> newCode() async {
  final bytes = await (await _cipher.newSecretKey()).extractBytes();
  return 'cpair1:${await _id(bytes)}:${_pack(bytes)}';
}

Future<SecretKey> readCode(String code) async {
  final p = code.trim().split(':');
  if (p.length != 3 || p[0] != 'cpair1' || p[2].length != 43) {
    throw const FormatException();
  }
  final b = base64Url.decode(base64Url.normalize(p[2]));
  if (b.length != 32 || _pack(b) != p[2] || await _id(b) != p[1]) {
    throw const FormatException();
  }
  return SecretKey(b);
}

Future<String> protect(String payload, String code) async {
  Snapshot.parse(payload);
  final data = utf8.encode(payload);
  if (data.length > 8192) throw const FormatException();
  final padded = [
    ...data,
    ...List.filled((1024 - data.length % 1024) % 1024, 32),
  ];
  final box = await _cipher.encrypt(
    padded,
    secretKey: await readCode(code),
    aad: _aad,
  );
  return jsonEncode({
    'version': 1,
    'alg': 'AES-256-GCM',
    'iv': _pack(box.nonce),
    'ciphertext': _pack([...box.cipherText, ...box.mac.bytes]),
  });
}

Future<String> openEnvelope(String raw, String code) async {
  if (raw.length > 16384) throw const FormatException();
  final x = jsonDecode(raw);
  if (x is! Map ||
      x.length != 4 ||
      x['version'] != 1 ||
      x['alg'] != 'AES-256-GCM') {
    throw const FormatException();
  }
  final iv = base64Url.decode(base64Url.normalize(x['iv']));
  final b = base64Url.decode(base64Url.normalize(x['ciphertext']));
  if (iv.length != 12 || b.length < 17 || b.length > 8208) {
    throw const FormatException();
  }
  final box = SecretBox(
    b.sublist(0, b.length - 16),
    nonce: iv,
    mac: Mac(b.sublist(b.length - 16)),
  );
  final plain = utf8
      .decode(
        await _cipher.decrypt(box, secretKey: await readCode(code), aad: _aad),
      )
      .trimRight();
  Snapshot.parse(plain);
  return plain;
}
