import 'dart:async';
import 'dart:convert';

import 'envelope.dart';
import 'files.dart';
import 'guard.dart';
import 'qr_photo_stub.dart' if (dart.library.io) 'qr_photo.dart';

import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'handbook.dart';

import 'qr_camera.dart';

import 'package:qr_flutter/qr_flutter.dart';

import 'cycle.dart';
import 'partner_summary.dart';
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

class _SharePageState extends State<SharePage> with WidgetsBindingObserver {
  final selected = <String>{};
  List<String> codes = [];
  int index = 0;
  Timer? timer;
  String? code;
  bool busy = false, reveal = false;
  int generation = 0;
  bool reduced = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = MediaQuery.disableAnimationsOf(context);
    if (next && !reduced) timer?.cancel();
    reduced = next;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      generation++;
      hide();
    }
  }

  void hide() {
    timer?.cancel();
    if (mounted) {
      setState(() {
        codes = [];
        reveal = false;
        index = 0;
      });
    }
  }

  void play() {
    timer?.cancel();
    if (codes.length < 2) return;
    timer = Timer.periodic(const Duration(milliseconds: 800), (_) {
      if (mounted && codes.isNotEmpty) {
        setState(() => index = (index + 1) % codes.length);
      }
    });
  }

  void step(int delta) {
    timer?.cancel();
    setState(() => index = (index + delta) % codes.length);
  }

  String payload() => Snapshot.make(
    widget.r,
    widget.mood,
    selected,
    DateTime.now(),
    requests: widget.requests,
  );

  Future<void> show({bool file = false}) async {
    if (busy) return;
    final id = generation;
    setState(() => busy = true);
    try {
      final raw = payload();
      final data = code == null ? raw : await protect(raw, code!);
      if (!mounted || id != generation) return;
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
      if (!reduced) play();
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
    WidgetsBinding.instance.removeObserver(this);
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
      appBar: AppBar(
        actions: const [HelpButton(HelpSection.qr)],
        title: const Text('Поделиться'),
      ),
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
                onChanged: busy
                    ? null
                    : (v) => setState(() {
                        if (v == true) {
                          selected.add(opt.key);
                        } else {
                          selected.remove(opt.key);
                        }
                      }),
              ),
            if (options.isNotEmpty)
              PreviewSummaryButton(
                buildPayload: payload,
                count: busy ? 0 : selected.length,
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
                  Text('Идентификатор: ${codeLabel(code!)}'),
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
            if (codes.length > 1) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: tr('Предыдущий кадр'),
                    onPressed: () => step(-1),
                    icon: const Icon(Icons.skip_previous),
                  ),
                  IconButton(
                    tooltip: tr(
                      timer?.isActive == true ? 'Пауза' : 'Воспроизвести',
                    ),
                    onPressed: () {
                      if (timer?.isActive == true) {
                        timer?.cancel();
                      } else {
                        play();
                      }
                      setState(() {});
                    },
                    icon: Icon(
                      timer?.isActive == true
                          ? Icons.pause_circle_outline
                          : Icons.play_circle_outline,
                    ),
                  ),
                  IconButton(
                    tooltip: tr('Следующий кадр'),
                    onPressed: () => step(1),
                    icon: const Icon(Icons.skip_next),
                  ),
                ],
              ),
              Text(
                reduced && timer?.isActive != true
                    ? 'Кадры меняются вручную. Используйте стрелки или нажмите «Воспроизвести».'
                    : 'Если один кадр не считывается, остановите показ и выберите его вручную.',
                textAlign: TextAlign.center,
              ),
            ],
            gap,
            OutlinedButton(onPressed: hide, child: const Text('Скрыть код')),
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
  const Receive({super.key, this.photo = pickQrPhoto});
  final Future<String?> Function() photo;
  @override
  State<Receive> createState() => _ReceiveState();
}

class _ReceiveState extends State<Receive> with WidgetsBindingObserver {
  final input = TextEditingController();
  Assembly receiving = Assembly();
  bool camera = false, done = false;
  bool reading = false, picking = false;
  int revision = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && camera) {
      setState(() => camera = false);
    }
  }

  void reset({bool forget = false}) {
    revision++;
    input.clear();
    setState(() {
      camera = false;
      error = null;
      receiving = Assembly();
      if (forget) session = null;
    });
  }

  Future<void> pick(bool image) async {
    if (picking || reading || done) return;
    final id = revision;
    setState(() {
      camera = false;
      picking = true;
      error = null;
    });
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || revision != id) return;
      final value = image ? await widget.photo() : await pickSummary();
      if (mounted && value != null && revision == id) await take(value);
    } catch (_) {
      if (mounted && revision == id) {
        setState(
          () => error = image
              ? 'Нужен снимок с одним QR-кодом до 10 МБ.'
              : 'Нужен файл сводки JSON до 16 КБ.',
        );
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  String? session;
  String? error;
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    input.dispose();
    super.dispose();
  }

  Future<void> take(String raw) async {
    if (done || reading || !mounted) return;
    final id = revision;
    reading = true;
    try {
      if (raw.length > 32768) throw const FormatException();
      final text = raw.trim();
      if (text.isEmpty) throw const FormatException();
      if (text.startsWith('cpair1:')) {
        input.clear();
        if (receiving.parts.isNotEmpty) {
          setState(() {
            camera = false;
            error = 'Это код пары. Чтобы сменить код, сначала нажмите «Начать заново».';
          });
          return;
        }
        await readCode(text);
        if (!mounted || id != revision) return;
        setState(() {
          session = text;
          camera = false;
          error = null;
          receiving = Assembly();
        });
        return;
      }
      final trial = receiving.copy();
      final plain = text.startsWith('{');
      final lines = plain
          ? [text]
          : const LineSplitter()
                .convert(text)
                .where((s) => s.trim().isNotEmpty);
      String? data;
      for (final line in lines) {
        data = plain ? line : trial.add(line);
      }
      if (data != null) {
        final decoded = jsonDecode(data);
        final protected = decoded is Map && decoded.containsKey('ciphertext');
        if (protected && session == null) {
          setState(() {
            camera = false;
            receiving = Assembly();
            error = 'Сначала отсканируйте код пары, затем повторите передачу.';
          });
          return;
        }
        if (session != null) {
          data = await openEnvelope(data, session!);
          if (!mounted || id != revision) return;
        }
        Snapshot.parse(data);
        if (ModalRoute.of(context)?.isCurrent != true) return;
        done = true;
        Navigator.pop(context, data);
        return;
      }
      input.clear();
      setState(() {
        receiving = trial;
        error = null;
      });
    } catch (_) {
      if (!mounted || id != revision) return;
      setState(() {
        error = receiving.parts.isEmpty
            ? 'Не удалось прочитать сводку. Проверьте формат и код пары.'
            : 'Кадр не подошёл. Собранные кадры сохранены. Для другой сводки начните заново.';
      });
    } finally {
      reading = false;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      actions: const [HelpButton(HelpSection.qr)],
      title: const Text('Получить сводку'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        title('Откройте QR на втором телефоне'),
        if (session != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.lock_outline),
            title: const Text('Код принят. Теперь откройте защищённую сводку.'),
            subtitle: Text('Идентификатор: ${codeLabel(session!)}'),
            trailing: IconButton(
              tooltip: tr('Забыть код'),
              icon: const Icon(Icons.close),
              onPressed: () => reset(forget: true),
            ),
          ),
        if (camera && cameraScanAvailable)
          QrCamera(
            onRead: (value) {
              if (mounted && camera && !picking) take(value);
            },
          ),
        gap,
        if (cameraScanAvailable)
          FilledButton.icon(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: picking
                ? null
                : () {
                    FocusScope.of(context).unfocus();
                    setState(() => camera = !camera);
                  },
            label: Text(camera ? 'Остановить камеру' : 'Сканировать QR'),
          ),
        if (receiving.total != null) ...[
          gap,
          Semantics(
            liveRegion: true,
            child: Text(
              'Получено: ${receiving.parts.length} из ${receiving.total}',
            ),
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: receiving.parts.length / receiving.total!,
            minHeight: 6,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(height: 6),
          Text(
            'Остались кадры: ${receiving.missing.take(8).join(", ")}${receiving.missing.length > 8 ? "…" : ""}',
          ),
          const Text(
            'На втором телефоне приостановите показ и выберите пропущенный кадр. Повторы не мешают.',
          ),
          TextButton.icon(
            onPressed: () => reset(),
            icon: const Icon(Icons.refresh),
            label: const Text('Начать заново'),
          ),
        ],
        if (cameraScanAvailable)
          TextButton.icon(
            onPressed: picking ? null : () => pick(true),
            icon: const Icon(Icons.image_outlined),
            label: const Text('QR из изображения'),
          ),
        TextButton.icon(
          onPressed: picking ? null : () => pick(false),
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
          decoration: InputDecoration(
            labelText: tr('Или вставьте текст сводки'),
            border: OutlineInputBorder(),
          ),
        ),
        gap,
        OutlinedButton(
          onPressed: picking ? null : () => take(input.text),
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
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s != null)
          SharedSummary(s)
        else
          Panel([
            const Align(
              alignment: Alignment.centerLeft,
              child: Icon(Icons.favorite_border_rounded, size: 36),
            ),
            gap,
            helpTitle('Пока нет сводки', HelpSection.qr, 'Получить сводку'),
            const Text(
              'Попросите показать QR-код. Вы увидите только то, чем с вами решили поделиться.',
            ),
          ], tint: true),
        FilledButton.icon(
          onPressed: receive,
          icon: const Icon(Icons.qr_code_scanner),
          label: Text(s == null ? 'Получить сводку' : 'Обновить по QR'),
        ),
        gap,
        Panel([
          helpTitle('Как поддержать', HelpSection.sync, 'Сводка партнёра'),
          Text(
            s != null &&
                    (!s.isForDay(now) ||
                        DateTime.parse(s.published).isAfter(now))
                ? 'Спросите, как сейчас дела, прежде чем опираться на прошлые пожелания.'
                : s != null && s.requests.isNotEmpty
                ? switch (s.requests.first) {
                    'warm_tea' => '«Хочешь, я заварю чай? Какой тебе сейчас больше нравится?»',
                    'walk' => '«Можем недолго пройтись рядом с домом. Если устанешь, сразу вернёмся».',
                    'silence' =>
                      '«Я рядом. Можешь не отвечать, если хочется тишины».',
                    'movie' => '«Давай выберем что-нибудь лёгкое. Если захочешь спать, досмотрим в другой раз».',
                    _ => '«Могу приготовить ужин или заняться уборкой. Что было бы полезнее?»',
                  }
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
