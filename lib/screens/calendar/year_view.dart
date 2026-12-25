import 'package:material_ui/material_ui.dart';

import '../../l10n/smena_l10n.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

/// 12 mini-month cards showing colored shift dots/squares per day.
/// Tapping any month jumps back to Month view for that year and month.
class YearView extends StatelessWidget {
  const YearView({
    super.key,
    required this.store,
    required this.year,
    required this.onYearChanged,
    required this.onSelectMonth,
  });

  final SmenaStore store;
  final int year;
  final ValueChanged<int> onYearChanged;
  final void Function(int year, int month) onSelectMonth;

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    final l10n = store.l10n;
    final today = DateKeyUtils.todayKey();
    final firstDay = store.settings.firstDayOfWeek;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Row(
            children: [
              IconButton(
                onPressed: () => onYearChanged(year - 1),
                icon: Icon(Icons.chevron_left_rounded, color: colors.textPrimary),
              ),
              Expanded(
                child: Text(
                  '$year',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => onYearChanged(year + 1),
                icon: Icon(Icons.chevron_right_rounded, color: colors.textPrimary),
              ),
            ],
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth >= 560 ? 3 : 2;
              return GridView.builder(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 110),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: cols == 3 ? 0.96 : 0.98,
                ),
                itemCount: 12,
                itemBuilder: (_, idx) {
                  final month = idx + 1;
                  return _MiniMonthCard(
                    store: store,
                    year: year,
                    month: month,
                    todayKey: today,
                    firstDayOfWeek: firstDay,
                    l10n: l10n,
                    colors: colors,
                    onTap: () => onSelectMonth(year, month),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _MiniMonthCard extends StatelessWidget {
  const _MiniMonthCard({
    required this.store,
    required this.year,
    required this.month,
    required this.todayKey,
    required this.firstDayOfWeek,
    required this.l10n,
    required this.colors,
    required this.onTap,
  });

  final SmenaStore store;
  final int year;
  final int month;
  final String todayKey;
  final int firstDayOfWeek;
  final SmenaL10n l10n;
  final SmenaColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final firstKey = DateKeyUtils.monthStartKey(year, month);
    final gridStart = DateKeyUtils.weekStartKey(firstKey, firstDayOfWeek);
    final weekdays = l10n.orderedWeekdays(firstDayOfWeek);
    final isCurrentMonth =
        todayKey.startsWith('$year-${month.toString().padLeft(2, '0')}');

    return Material(
      color: colors.surfaceCard,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isCurrentMonth
                  ? colors.accentBlue.withValues(alpha: 0.65)
                  : colors.glassBorder,
              width: isCurrentMonth ? 1.2 : 0.5,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 2, bottom: 6),
                child: Text(
                  l10n.monthName(month),
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: isCurrentMonth
                        ? colors.accentBlue
                        : colors.textPrimary,
                  ),
                ),
              ),
              Row(
                children: [
                  for (final wd in weekdays)
                    Expanded(
                      child: Text(
                        l10n.weekdayShort(wd)[0],
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: colors.textMuted,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Expanded(
                child: Column(
                  children: List.generate(6, (row) {
                    return Expanded(
                      child: Row(
                        children: List.generate(7, (col) {
                          final key =
                              DateKeyUtils.addDays(gridStart, row * 7 + col);
                          final dt = DateKeyUtils.parseDateKey(key);
                          final inMonth = dt.month == month && dt.year == year;
                          final isToday = key == todayKey;
                          final shifts = inMonth
                              ? store.shiftsForDate(key, onlyVisibleJobs: true)
                              : const [];
                          final firstTpl = shifts.isNotEmpty
                              ? store.templateById(shifts.first.templateId)
                              : null;
                          final dotColor = firstTpl != null
                              ? Color(firstTpl.colorValue)
                              : null;

                          return Expanded(
                            child: Center(
                              child: Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  color: isToday
                                      ? colors.todayFill
                                      : (dotColor?.withValues(alpha: 0.85)),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  inMonth ? '${dt.day}' : '',
                                  style: TextStyle(
                                    fontFamily: smenaFontFamily,
                                    fontSize: 9,
                                    fontWeight: (isToday || dotColor != null)
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                    color: isToday
                                        ? colors.todayText
                                        : (dotColor != null
                                            ? Colors.white
                                            : colors.textSecondary),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
