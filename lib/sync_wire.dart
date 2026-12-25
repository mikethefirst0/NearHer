import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:http/http.dart' as http;

import 'envelope.dart';

const sharedLabels = {
  'phase': 'Фаза цикла',
  'nextPeriodWindow': 'Окно следующей менструации',
  'dayStatus': 'Самочувствие сегодня',
  'careChecklist': 'Просьбы о помощи',
};

enum Channel { relay, webdav }

enum LinkProblem {
  address,
  denied,
  empty,
  large,
  server,
  timeout,
  offline,
  invalid,
  storage,
}

const hints = {
  LinkProblem.address: 'Нужен прямой HTTPS-адрес папки без логина, параметров и перенаправлений.',
  LinkProblem.denied:
      'Сервер отклонил доступ. Проверьте логин и права на файл.',
  LinkProblem.empty: 'Сводки пока нет. Попросите отправить ещё раз.',
  LinkProblem.large: 'Размер сообщения превышает допустимый.',
  LinkProblem.server: 'Сервер не принял запрос. Проверьте адрес и права.',
  LinkProblem.timeout: 'Сервер не ответил вовремя.',
  LinkProblem.offline: 'Не удалось подключиться. Проверьте интернет.',
  LinkProblem.invalid:
      'Сводка не прошла проверку. Проверьте код пары и дату на телефоне.',
  LinkProblem.storage:
      'Не удалось сохранить подключение. Передача остановлена.',
};
Uri davUri(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      raw.contains('\\') ||
      uri.pathSegments.any((s) => s == '..' || s == '.' || s.contains('/'))) {
    throw LinkProblem.address;
  }
  if (uri.path.endsWith('.json')) return uri;
  return uri.replace(
    pathSegments: [
      ...uri.pathSegments.where((s) => s.isNotEmpty),
      'snapshot.enc.json',
    ],
  );
}

Future<String> relayTopic(String code) async {
  await readCode(code);
  final value = code.substring('cpair1:'.length);
  final hash = await Sha256().hash(
    utf8.encode('nearher-relay-topic:v1:$value'),
  );
  return 'nearher-${hash.bytes.take(20).map((b) => b.toRadixString(16).padLeft(2, '0')).join()}';
}

class LinkConfig {
  final bool partner;
  final Channel channel;
  final String code, endpoint, user, password;
  final Set<String> fields;
  final DateTime? last;
  final bool paused;
  LinkConfig({
    required this.partner,
    required this.channel,
    required this.code,
    this.endpoint = '',
    this.user = '',
    this.password = '',
    Set<String> fields = const {},
    this.last,
    this.paused = false,
  }) : fields = Set.unmodifiable(fields);
  Future<void> validate() async {
    if (partner
        ? fields.isNotEmpty
        : fields.isEmpty || !fields.every(sharedLabels.containsKey)) {
      throw LinkProblem.invalid;
    }
    if (channel == Channel.webdav) {
      davUri(endpoint);
      if (user.contains(':') || (password.isNotEmpty && user.isEmpty)) {
        throw LinkProblem.address;
      }
    }
    if (channel == Channel.relay &&
        (user.isNotEmpty || password.isNotEmpty || endpoint.isNotEmpty)) {
      throw LinkProblem.invalid;
    }
    await readCode(code);
  }

  LinkConfig update({Set<String>? selected, bool? pause}) => LinkConfig(
    partner: partner,
    channel: channel,
    code: code,
    endpoint: endpoint,
    user: user,
    password: password,
    fields: selected ?? fields,
    paused: pause ?? paused,
  );
  String encode(
    DateTime? time, {
    List<Map<String, Object>> history = const [],
  }) => jsonEncode({
    'v': 1,
    'partner': partner,
    'channel': channel.name,
    'code': code,
    'endpoint': endpoint,
    'user': user,
    'password': password,
    'fields': fields.toList(),
    'last': time?.toUtc().toIso8601String(),
    'paused': paused,
    'history': history,
  });
  static Future<LinkConfig> decode(String value) async {
    final data = jsonDecode(value);
    if (data['v'] != 1) throw LinkProblem.storage;
    final c = LinkConfig(
      partner: data['partner'],
      channel: Channel.values.byName(data['channel']),
      code: data['code'],
      endpoint: data['endpoint'],
      user: data['user'],
      password: data['password'],
      fields: Set.from(data['fields']),
      last: data['last'] == null ? null : DateTime.parse(data['last']),
      paused: data['paused'] ?? false,
    );
    await c.validate();
    return c;
  }
}

class Wire {
  final http.Client Function() create;
  Wire({http.Client Function()? factory}) : create = factory ?? http.Client.new;
  http.Client? _client;
  void cancel() {
    _client?.close();
    _client = null;
  }

  Future<String?> exchange(LinkConfig config, {String? envelope}) async {
    final read = config.partner;
    if (read != (envelope == null)) throw LinkProblem.invalid;
    final relay = config.channel == Channel.relay;
    if (envelope != null) {
      if (utf8.encode(envelope).length > (relay ? 4096 : 16384)) {
        throw LinkProblem.large;
      }
      final x = jsonDecode(envelope);
      if (x is! Map ||
          x.length != 4 ||
          x['version'] != 1 ||
          x['alg'] != 'AES-256-GCM' ||
          x['iv'] is! String ||
          x['ciphertext'] is! String) {
        throw LinkProblem.invalid;
      }
    }
    final client = create();
    _client = client;
    try {
      final uri = relay
          ? Uri.https(
              'ntfy.sh',
              '/${await relayTopic(config.code)}${read ? '/json' : ''}',
              read ? {'poll': '1', 'since': 'latest'} : null,
            )
          : davUri(config.endpoint);
      if (_client != client) throw LinkProblem.offline;
      final req =
          http.Request(
              read
                  ? 'GET'
                  : relay
                  ? 'POST'
                  : 'PUT',
              uri,
            )
            ..followRedirects = false
            ..maxRedirects = 0;
      if (!relay && config.user.isNotEmpty) {
        req.headers['Authorization'] =
            'Basic ${base64Encode(utf8.encode('${config.user}:${config.password}'))}';
      }
      if (read) {
        req.headers['Cache-Control'] = 'no-cache';
      } else {
        req.headers['Content-Type'] = relay
            ? 'text/plain; charset=utf-8'
            : 'application/json';
        req.bodyBytes = utf8.encode(envelope!);
      }
      final response = await client
          .send(req)
          .timeout(const Duration(seconds: 15));
      final status = response.statusCode;
      if (status == 401 || status == 403) throw LinkProblem.denied;
      if (status >= 300 && status < 400) throw LinkProblem.address;
      if (status == 404 && read) throw LinkProblem.empty;
      if (status < 200 || status >= 300) throw LinkProblem.server;
      if (!read) return null;
      final limit = relay ? 32768 : 16384;
      if ((response.contentLength ?? 0) > limit) throw LinkProblem.large;
      final bytes = <int>[];
      await response.stream
          .forEach((chunk) {
            if (bytes.length + chunk.length > limit) throw LinkProblem.large;
            bytes.addAll(chunk);
          })
          .timeout(const Duration(seconds: 15));
      final raw = utf8.decode(bytes).trim();
      if (raw.isEmpty) throw LinkProblem.empty;
      if (!relay) return raw;
      for (final line in raw.split('\n').reversed) {
        final event = jsonDecode(line);
        if (event is Map &&
            event['event'] == 'message' &&
            event['message'] is String) {
          return event['message'];
        }
      }
      throw LinkProblem.empty;
    } on TimeoutException {
      throw LinkProblem.timeout;
    } on LinkProblem {
      rethrow;
    } on FormatException {
      throw LinkProblem.invalid;
    } catch (_) {
      throw LinkProblem.offline;
    } finally {
      client.close();
      if (_client == client) _client = null;
    }
  }
}
