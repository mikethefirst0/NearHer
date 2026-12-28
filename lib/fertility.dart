import 'package:material_ui/material_ui.dart' hide Text;

import 'lang.dart';

import 'cycle.dart';
import 'journal.dart';
import 'style.dart';

// Local presentation only. Do not add this preference or its dates to Snapshot.
class FertilityEstimate {
  final DateTime start, end;
  const FertilityEstimate._(this.start, this.end);
  bool contains(DateTime d) => !d.isBefore(start) && !d.isAfter(end);

  static int count(Rhythm r) =>
      r.periods.take(r.limit).where(r.included).length;
  static String? reason(Rhythm r) {
    if (r.manualPaused) return 'Прогнозы на паузе. Даты скрыты.';
    if (r.limit < 3) {
      return 'Увеличьте число циклов для прогноза хотя бы до трёх.';
    }
    final n = count(r);
    if (n < 3) {
      return 'Нужно три менструации. Учтено: $n из 3. Исключённые записи не считаются.';
    }
    if (!r.included(r.periods.first)) {
      return 'Текущий цикл исключён из расчёта.';
    }
    final days = r.average;
    if (days == null || days < 21 || days > 45) {
      return 'Для текущей длины цикла оценка не показывается.';
    }
    final next = r.next;
    if (next == null || next.isBefore(r.today)) {
      return 'Расчётная дата месячных прошла. Ждём следующей отметки.';
    }
    if (r.periods.first.length >= days - 19) {
      return 'Оценка пересекается с отмеченными месячными. Даты скрыты.';
    }
    final end = r.periods.first.start.add(Duration(days: days - 15));
    final start = end.subtract(const Duration(days: 5));
    if (r.overlapsPause(start, end)) {
      return 'Фертильное окно попадает на период паузы. Даты скрыты.';
    }
    return null;
  }

  // ASRM, Optimizing natural fertility (2022), calendar method:
  // https://www.asrm.org/practice-guidance/practice-committee-documents/optimizing-natural-fertility-a-committee-opinion-2021/
  static FertilityEstimate? forOwner(Journal j, Rhythm r) {
    if (!j.estimateFertileWindow ||
        j.partner != false ||
        j.discreet ||
        reason(r) != null) {
      return null;
    }
    final end = r.periods.first.start.add(Duration(days: r.average! - 15));
    return FertilityEstimate._(end.subtract(const Duration(days: 5)), end);
  }
}

class FertilityNote extends StatelessWidget {
  const FertilityNote(this.range, {super.key});
  final FertilityEstimate range;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.spa_outlined, color: c.primary, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Фертильное окно · ориентир',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                Text(
                  '${pretty(range.start)} – ${pretty(range.end)}',
                  style: TextStyle(
                    color: c.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Овуляция может сместиться. Не используйте эти даты для контрацепции.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
