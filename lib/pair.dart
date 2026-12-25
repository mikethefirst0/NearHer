import 'dart:async';
import 'dart:convert';

import 'envelope.dart';
import 'files.dart';
import 'guard.dart';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'cycle.dart';
import 'planning.dart';
import 'snapshot.dart';
import 'style.dart';

class SharePage extends StatefulWidget {
  const SharePage(this.r, this.mood, {super.key, this.requests = const {}});
  final Set<String> requests;
  final Rhythm r;
  final String? mood;
  @override
  State<SharePage> createState() => _SharePageState();
}

class _SharePageState extends State<SharePage> {
  final selected = <String>{};
  List<String> codes = [];
  int index = 0;
  Timer? timer;
  String? code;
  bool busy = false, reveal = false;
  Future<void> show({bool file = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final raw = Snapshot.make(
        widget.r,
        widget.mood,
        selected,
        DateTime.now(),
        requests: widget.requests,
      );
      final data = code == null ? raw : await protect(raw, code!);
      if (!mounted) return;
      if (file) {
        await shareTextFile(
          data,
          'nearher-${iso(widget.r.today)}${code == null ? '' : '.cpair'}.json',
        );
        return;
      }
      setState(() {
        reveal = false;
        codes = frames(data);
        index = 0;
      });
      if (codes.length > 1) {
        timer = Timer.periodic(
          const Duration(milliseconds: 800),
          (_) => setState(() => index = (index + 1) % codes.length),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Не удалось подготовить сводку. Повторите попытку.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    final options = {
      if (r.day != null) 'phase': phases[r.phase]!,
      if (widget.mood != null) 'dayStatus': moods[widget.mood]!,
      if (widget.requests.isNotEmpty)
        'careChecklist': widget.requests.map((id) => care[id]!).join(', '),
      if (r.window != null)
        'nextPeriodWindow':
            'Прогноз: ${pretty(date(r.window!['startDate']!))} – ${pretty(date(r.window!['endDate']!))}',
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Поделиться')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (codes.isEmpty) ...[
            title('Что увидит партнёр?'),
            if (options.isEmpty)
              const Text('Сначала сделайте отметку на экране «Сегодня».'),
            for (final opt in options.entries)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(opt.value),
                subtitle: Text(
                  opt.key == 'phase'
                      ? 'Предполагаемая фаза'
                      : opt.key == 'careChecklist'
                      ? 'Как помочь'
                      : opt.key == 'dayStatus'
                      ? 'Самочувствие'
                      : 'Следующая менструация',
                ),
                value: selected.contains(opt.key),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    selected.add(opt.key);
                  } else {
                    selected.remove(opt.key);
                  }
                }),
              ),
            gap,
            Text(
              code == null
                  ? 'Передача без шифрования. Код или файл сможет прочитать любой получатель. История и привычки останутся здесь.'
                  : 'Сводка будет зашифрована. Сначала передайте код пары отдельно.',
            ),
            gap,
            FilledButton(
              onPressed: selected.isEmpty || busy ? null : () => show(),
              child: const Text('Показать QR-код'),
            ),
            TextButton.icon(
              onPressed: selected.isEmpty || busy
                  ? null
                  : () => show(file: true),
              icon: const Icon(Icons.ios_share),
              label: const Text('Отправить файлом'),
            ),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Дополнительно'),
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Шифрование'),
                  subtitle: const Text(
                    'Новый код для этого сеанса. Не закрывайте экран до получения сводки.',
                  ),
                  value: code != null,
                  onChanged: busy
                      ? null
                      : (v) async {
                          setState(() => busy = true);
                          try {
                            final value = v ? await newCode() : null;
                            if (mounted) {
                              setState(() {
                                code = value;
                                reveal = false;
                              });
                            }
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Защита недоступна. Передача не начата.',
                                  ),
                                ),
                              );
                            }
                          } finally {
                            if (mounted) setState(() => busy = false);
                          }
                        },
                ),
                if (code != null) ...[
                  TextButton(
                    onPressed: () => setState(() => reveal = !reveal),
                    child: Text(reveal ? 'Скрыть код' : 'Показать код пары'),
                  ),
                  if (reveal) ...[
                    const Text(
                      'Сканируйте на втором телефоне через «Получить сводку». Не отправляйте код вместе с файлом.',
                    ),
                    QrImageView(
                      data: code!,
                      size: 230,
                      backgroundColor: Colors.white,
                      padding: const EdgeInsets.all(18),
                    ),
                    SelectableText(code!),
                  ],
                ],
              ],
            ),
          ] else ...[
            title('Наведите камеру второго телефона'),
            Center(
              child: QrImageView(
                data: codes[index],
                size: 280,
                backgroundColor: Colors.white,
                padding: const EdgeInsets.all(22),
              ),
            ),
            gap,
            Text(
              'Кадр ${index + 1} из ${codes.length}',
              textAlign: TextAlign.center,
            ),
            gap,
            OutlinedButton(
              onPressed: () {
                timer?.cancel();
                setState(() => codes = []);
              },
              child: const Text('Скрыть код'),
            ),
            ExpansionTile(
              title: const Text('Передать текстом'),
              children: [SelectableText(codes.join('\n'))],
            ),
          ],
        ],
      ),
    );
  }
}

class Receive extends StatefulWidget {
  const Receive({super.key});
  @override
  State<Receive> createState() => _ReceiveState();
}

class _ReceiveState extends State<Receive> {
  final input = TextEditingController();
  Assembly receiving = Assembly();
  bool camera = false, done = false;
  bool reading = false;
  String? session;
  String? error;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> take(String raw) async {
    if (done || reading || !mounted) return;
    reading = true;
    try {
      if (raw.length > 32768) throw const FormatException();
      final text = raw.trim();
      if (text.startsWith('cpair1:')) {
        await readCode(text);
        if (!mounted) return;
        input.clear();
        setState(() {
          session = text;
          camera = false;
          error = null;
          receiving = Assembly();
        });
        return;
      }
      for (final line in text.startsWith('{') ? [text] : text.split('\n')) {
        var data = line.startsWith('{') ? line : receiving.add(line);
        if (data != null) {
          final protected =
              jsonDecode(data) is Map &&
              (jsonDecode(data) as Map).containsKey('ciphertext');
          if (protected && session == null) {
            setState(() {
              camera = false;
              receiving = Assembly();
              error =
                  'Сначала отсканируйте код пары, затем повторите передачу.';
            });
            return;
          }
          if (session != null) {
            data = await openEnvelope(data, session!);
            if (!mounted) return;
          }
          Snapshot.parse(data);
          done = true;
          Navigator.pop(context, data);
          return;
        }
      }
      setState(() => error = null);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        camera = false;
        receiving = Assembly();
        error = 'Не удалось прочитать сводку. Проверьте формат и код пары.';
      });
    } finally {
      reading = false;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Получить сводку')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        title('Откройте QR на втором телефоне'),
        if (session != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.lock_outline),
            title: const Text('Код принят. Теперь откройте защищённую сводку.'),
            trailing: IconButton(
              tooltip: 'Забыть код',
              icon: const Icon(Icons.close),
              onPressed: reading
                  ? null
                  : () => setState(() {
                      session = null;
                      receiving = Assembly();
                      input.clear();
                    }),
            ),
          ),
        if (camera && cameraScanAvailable)
          SizedBox(
            height: 300,
            child: MobileScanner(
              onDetect: (capture) {
                for (final b in capture.barcodes) {
                  if (b.rawValue != null) take(b.rawValue!);
                }
              },
              errorBuilder: (_, _) => const Center(
                child: Text(
                  'Камера недоступна. Проверьте разрешения или вставьте код.',
                ),
              ),
            ),
          ),
        gap,
        if (cameraScanAvailable)
          FilledButton.icon(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () => setState(() => camera = !camera),
            label: Text(camera ? 'Остановить камеру' : 'Сканировать QR'),
          ),
        if (receiving.total != null)
          Text('Получено: ${receiving.parts.length} из ${receiving.total}'),
        if (receiving.total != null)
          LinearProgressIndicator(
            value: receiving.parts.length / receiving.total!,
          ),
        TextButton.icon(
          onPressed: () async {
            setState(() => camera = false);
            try {
              final s = await pickSummary();
              if (s != null && mounted) await take(s);
            } catch (_) {
              if (mounted) {
                setState(() => error = 'Нужен файл сводки JSON до 16 КБ.');
              }
            }
          },
          icon: const Icon(Icons.folder_open),
          label: const Text('Открыть файл'),
        ),
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        gap,
        TextField(
          controller: input,
          minLines: 2,
          maxLines: 4,
          enableSuggestions: false,
          autocorrect: false,
          decoration: const InputDecoration(
            labelText: 'Или вставьте текст сводки',
            border: OutlineInputBorder(),
          ),
        ),
        gap,
        OutlinedButton(
          onPressed: () => take(input.text),
          child: const Text('Прочитать'),
        ),
      ],
    ),
  );
}

class PartnerView extends StatelessWidget {
  const PartnerView(this.snapshot, this.receive, {super.key});
  final Snapshot? snapshot;
  final VoidCallback receive;
  @override
  Widget build(BuildContext context) {
    final s = snapshot;
    final stamp = s == null ? null : DateTime.parse(s.published).toLocal();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel([
          const Align(
            alignment: Alignment.centerLeft,
            child: Icon(Icons.favorite_border_rounded, size: 36),
          ),
          gap,
          title(
            s == null
                ? 'Пока нет сводки'
                : 'Сводка от ${pretty(stamp!)} · ${stamp.year}',
          ),
          if (s == null)
            const Text(
              'Попросите показать QR-код. Вы увидите только то, чем с вами решили поделиться.',
            )
          else ...[
            if (s.status != null) title(moods[s.status]!),
            if (s.phase != null) Text('Оценка фазы: ${phases[s.phase]}'),
            if (s.start != null)
              Text(
                'Прогноз: ${pretty(date(s.start!))} – ${pretty(date(s.end!))}',
              ),
            for (final key in s.requests) Text(care[key]!),
            gap,
            Text(freshness(stamp!, DateTime.now())),
            const Text('Разовая сводка. Самочувствие могло измениться.'),
          ],
        ], tint: true),
        FilledButton.icon(
          onPressed: receive,
          icon: const Icon(Icons.qr_code_scanner),
          label: Text(s == null ? 'Получить сводку' : 'Обновить по QR'),
        ),
        gap,
        Panel([
          title('Как поддержать'),
          Text(
            stamp != null && DateTime.now().difference(stamp).inHours >= 24
                ? 'Сводка не за сегодня. Сначала спросите, как сейчас дела.'
                : s != null && s.requests.isNotEmpty
                ? 'Пожелание: ${care[s.requests.first]}. Уточните, актуально ли оно сейчас.'
                : s?.status == 'want_silence'
                ? 'Предложите время в тишине. Не требуйте ответа.'
                : s?.status == 'low_energy'
                ? 'Спросите: «Я могу взять ужин на себя. Тебе это поможет?»'
                : 'Спросите: «Тебе хочется побыть вместе или отдохнуть в одиночестве?»',
          ),
        ]),
      ],
    );
  }
}
