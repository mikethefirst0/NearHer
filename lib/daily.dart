import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';
import 'feel.dart';

String dailyLabel(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

class DailyTile extends StatefulWidget {
  const DailyTile({super.key, this.forecast = false, this.paused = false});
  final bool forecast, paused;
  @override
  State<DailyTile> createState() => _DailyState();
}

class _DailyState extends State<DailyTile> with WidgetsBindingObserver {
  static const api = MethodChannel('nearher/day');
  int minute = -1, lead = -1;
  bool allowed = false,
      busy = false,
      blocked = false,
      failed = false,
      loaded = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    read();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !busy) read();
  }

  Future<void> read() async {
    try {
      final data = await api.invokeMapMethod<String, dynamic>('read');
      if (!mounted || data == null) return;
      setState(() {
        minute = data['minute'] as int;
        lead = (data['lead'] as int?) ?? -1;
        allowed = data['allowed'] == true;
        if (allowed) blocked = false;
        failed = false;
        loaded = true;
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> edit(bool enable) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      var value = -1;
      if (enable) {
        final initial = minute < 0 ? 1200 : minute;
        final time = await showTimePicker(
          context: context,
          initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
          helpText: tr('Мой день'),
        );
        if (time == null || !mounted) return;
        if (!allowed && await api.invokeMethod<bool>('permission') != true) {
          if (mounted) setState(() => blocked = true);
          return;
        }
        if (!mounted) return;
        value = time.hour * 60 + time.minute;
      }
      await api.invokeMethod<void>('save', value);
      if (mounted) setState(() => blocked = false);
      await read();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> remind(int days) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (days >= 0 &&
          !allowed &&
          await api.invokeMethod<bool>('permission') != true) {
        if (mounted) setState(() => blocked = true);
        return;
      }
      await api.invokeMethod<void>('lead', days);
      if (mounted) setState(() => blocked = false);
      await read();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (failed) {
      return TextButton(
        onPressed: read,
        child: const Text('Проверить напоминание ещё раз'),
      );
    }
    if (!loaded) return const SizedBox.shrink();
    final on = minute >= 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Минута для себя'),
          subtitle: Text(
            on
                ? 'Ежедневно около ${dailyLabel(minute)} · без личных подробностей'
                : 'Одно нейтральное напоминание в день',
          ),
          value: on,
          onChanged: busy ? null : edit,
        ),
        if (blocked || (on && !allowed))
          TextButton(
            onPressed: () async {
              try {
                await api.invokeMethod<void>('settings');
              } catch (_) {
                if (mounted) setState(() => failed = true);
              }
            },
            child: const Text('Уведомления запрещены · Настройки Android'),
          )
        else if (on)
          TextButton.icon(
            onPressed: busy ? null : () => edit(true),
            icon: const Icon(Icons.schedule),
            label: const Text('Изменить время'),
          ),
        if (widget.forecast) ...[
          SwitchListTile(
            key: const ValueKey('period-reminder'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Напомнить перед месячными'),
            subtitle: Text(
              lead >= 0
                  ? 'Около ${dailyLabel(on ? minute : 540)} · в тексте нет слов о цикле'
                  : 'Одно нейтральное уведомление за 1–3 дня до прогноза или в этот день',
            ),
            value: lead >= 0,
            onChanged: busy ? null : (v) => remind(v ? 2 : -1),
          ),
          if (lead >= 0)
            Wrap(
              spacing: 8,
              children: [
                for (final option in const [
                  (1, 'За день'),
                  (2, 'За 2 дня'),
                  (3, 'За 3 дня'),
                  (0, 'В день прогноза'),
                ])
                  ChoiceChip(
                    label: Text(option.$2),
                    selected: lead == option.$1,
                    onSelected: Feel.tick(
                      busy ? null : (_) => remind(option.$1),
                    ),
                  ),
              ],
            ),
          if (lead >= 0 && widget.paused)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Прогнозы приостановлены, поэтому напоминание не придёт.',
              ),
            ),
        ],
      ],
    );
  }
}
