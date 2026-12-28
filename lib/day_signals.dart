import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'cycle.dart';
import 'planning.dart';

enum DayShade {
  period('Месячные', 0xffa13259, 0xffb73660),
  forecast('Прогноз месячных', 0xffffcfdd, 0xff652f46),
  follicular('Фолликулярная', 0xffc5efe4, 0xff124c43),
  ovulation('Возможная овуляция', 0xffbcdcff, 0xff1f446b),
  luteal('Лютеиновая', 0xffe4d7ff, 0xff4c376c),
  before('Перед месячными', 0xffffe1a6, 0xff614417);

  const DayShade(this.label, this.light, this.dark);
  final String label;
  final int light, dark;
  Color fill(bool night) => Color(night ? dark : light);
  Color ink(bool night) =>
      this == period || night ? Colors.white : const Color(0xff222535);
}

class CalendarSignals {
  final Rhythm r;
  late final plan = Projection(r);
  CalendarSignals(this.r);
  DayShade? shade(DateTime day, {required bool marked}) {
    if (marked) return DayShade.period;
    if (r.manualPaused ||
        (!day.isBefore(r.today) && r.pausedOn(day)) ||
        r.periods.isEmpty) {
      return null;
    }
    final p = r.periods.where((p) => !p.start.isAfter(day)).firstOrNull;
    if (p == null || !r.included(p)) return null;
    final n = p.interval == 0 ? r.average : p.interval;
    if (n == null || n < 15 || n > 90) return null;
    var index = day.difference(p.start).inDays;
    if (p.interval == 0) {
      if (r.next == null || r.next!.isBefore(r.today)) return null;
      if (index >= n) {
        if (day.isBefore(r.today)) return null;
        final projected = plan.at(day);
        if (projected == null) return null;
        if (projected.phase == 'menstrual') return DayShade.forecast;
        index = projected.day - 1;
      } else if (index < p.length) {
        return null;
      } else if (day.isAfter(r.today) && index < plan.duration) {
        return DayShade.forecast;
      }
    } else if (index < p.length) {
      return null;
    }
    if (n - index <= 5) return DayShade.before;
    if (index + 1 <= n - 16) return DayShade.follicular;
    if (index + 1 <= n - 12) return DayShade.ovulation;
    return DayShade.luteal;
  }
}

class PmsHelp extends StatelessWidget {
  const PmsHelp({super.key});
  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        'ПМС: что важно знать',
        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
      ),
      SizedBox(height: 10),
      Text(
        'Предменструальный синдром (ПМС) — это симптомы, которые могут появляться за несколько дней или недель до месячных. Например, усталость, головная боль, вздутие или перемены настроения. У разных людей и в разных циклах они могут отличаться.',
      ),
      SizedBox(height: 12),
      Text(
        'Янтарный фон показывает последние пять дней расчётной лютеиновой фазы. Это ориентир календаря, а не прогноз ПМС. Оранжевый ромб появляется только после вашей отметки симптомов.',
      ),
      SizedBox(height: 12),
      Text(
        'Удерживайте дату без движения, откройте «ПМС» и отметьте ощущения. Ведите дневник хотя бы два цикла. Если симптомы мешают обычной жизни, обсудите записи с врачом.',
      ),
      SizedBox(height: 10),
      SelectableText(
        'NHS · PMS\nhttps://www.nhs.uk/conditions/pre-menstrual-syndrome/',
        style: TextStyle(fontSize: 12),
      ),
    ],
  );
}
