import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/holidays.dart';
import '../../l10n/smena_l10n.dart';
import '../../models/models.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';
import 'paint_toolbar.dart';

/// 7-day vertical schedule view showing rich shift cards, events, holidays,
/// and shared colleague shifts. Fully supports Paint Mode tap & rotation brush.
class WeekView extends StatelessWidget {
  const WeekView({
    super.key,
    required this.store,
    required this.anchorDateKey,
    required this.onAnchorChanged,
    required this.onDayTap,
    required this.onDayLongPress,
  });

  final SmenaStore store;
  final String anchorDateKey;
  final ValueChanged<String> onAnchorChanged;
  final ValueChanged<String> onDayTap;
  final ValueChanged<String> onDayLongPress;

  Future<void> _handlePaintTap(BuildContext context, String dateKey) async {
    final brush = store.selectedBrush;
    if (brush == null) return;
    if (brush.isRotation && brush.id != null) {
      final pattern = store.rotationById(brush.id!);
      if (pattern != null) {
        await showRotationHorizonPicker(
          context,
          store: store,
          pattern: pattern,
          startDateKey: dateKey,
        );
      }
      return;
    }
    if (store.settings.hapticsAndClicksEnabled) {
      HapticFeedback.selectionClick();
      SystemSound.play(SystemSoundType.click);
    }
    store.paintDate(dateKey);
  }

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    final l10n = store.l10n;
    final firstDay = store.settings.firstDayOfWeek;
    final use24h = store.settings.use24HourFormat;
    final weekStart = DateKeyUtils.weekStartKey(anchorDateKey, firstDay);
    final weekEnd = DateKeyUtils.addDays(weekStart, 6);
    final today = DateKeyUtils.todayKey();
    final isPaintMode = store.isPaintMode;

    final days = List<String>.generate(
      7,
      (i) => DateKeyUtils.addDays(weekStart, i),
    );
    final weekNum = DateKeyUtils.isoWeekNumber(weekStart);

    return Column(
      children: [
        // Week range bar
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          child: Row(
            children: [
              IconButton(
                onPressed: () => onAnchorChanged(
                  DateKeyUtils.addDays(weekStart, -7),
                ),
                icon: Icon(Icons.chevron_left_rounded, color: colors.textPrimary),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      '${l10n.formatShortDate(weekStart)} — ${l10n.formatShortDate(weekEnd)}',
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.textPrimary,
                      ),
                    ),
                    if (store.settings.showWeekNumbers)
                      Text(
                        '${l10n.weekShort}$weekNum',
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 11,
                          color: colors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => onAnchorChanged(
                  DateKeyUtils.addDays(weekStart, 7),
                ),
                icon: Icon(Icons.chevron_right_rounded, color: colors.textPrimary),
              ),
            ],
          ),
        ),
        // 7-day cards list
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 116),
            itemCount: days.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, idx) {
              final key = days[idx];
              final dt = DateKeyUtils.parseDateKey(key);
              final isToday = key == today;
              final isWeekend =
                  dt.weekday == DateTime.saturday || dt.weekday == DateTime.sunday;
              final shifts = store.shiftsForDate(key, onlyVisibleJobs: true);
              final events = store.eventsForDate(key);
              final shared = store.sharedEntriesForDate(key);
              final holidays = store.settings.showHolidayMarkers
                  ? HolidaysData.forDate(
                      key,
                      store.settings.holidayCountries,
                      store.settings.localeCode,
                    )
                  : const <HolidayItem>[];

              return Material(
                color: isWeekend ? colors.weekendColumn : colors.surfaceCard,
                borderRadius: BorderRadius.circular(18),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: isPaintMode
                      ? () => _handlePaintTap(context, key)
                      : () => onDayTap(key),
                  onLongPress: isPaintMode ? null : () => onDayLongPress(key),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isToday ? colors.todayFill : colors.glassBorder,
                        width: isToday ? 1.4 : 0.6,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Date badge column
                        Container(
                          width: 48,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: isToday
                                ? colors.todayFill
                                : colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            children: [
                              Text(
                                l10n.weekdayShort(dt.weekday),
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isToday
                                      ? colors.todayText.withValues(alpha: 0.7)
                                      : colors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${dt.day}',
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  height: 1.05,
                                  color: isToday
                                      ? colors.todayText
                                      : colors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Right content
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (holidays.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      for (final h in holidays)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: colors.shiftVacationAmber
                                                .withValues(alpha: 0.18),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            h.name,
                                            style: TextStyle(
                                              fontFamily: smenaFontFamily,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: colors.shiftVacationAmber,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              if (shifts.isEmpty &&
                                  events.isEmpty &&
                                  shared.isEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: Text(
                                    isPaintMode
                                        ? (l10n.isRu
                                            ? 'Нажмите, чтобы поставить смену'
                                            : 'Tap to paint shift')
                                        : l10n.noShiftsThisDay,
                                    style: TextStyle(
                                      fontFamily: smenaFontFamily,
                                      fontSize: 13,
                                      color: colors.textMuted,
                                    ),
                                  ),
                                ),
                              for (final entry in shifts) ...[
                                _WeekShiftRow(
                                  store: store,
                                  entry: entry,
                                  l10n: l10n,
                                  use24h: use24h,
                                  colors: colors,
                                ),
                                const SizedBox(height: 6),
                              ],
                              for (final evt in events)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 4),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          color: Color(evt.colorValue),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          evt.title,
                                          style: TextStyle(
                                            fontFamily: smenaFontFamily,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: colors.textPrimary,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Text(
                                        evt.isAllDay
                                            ? l10n.allDay
                                            : ShiftTemplate.formatMinutesOfDay(
                                                evt.startMinutes,
                                                use24h,
                                              ),
                                        style: TextStyle(
                                          fontFamily: smenaFontFamily,
                                          fontSize: 11,
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (shared.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      for (final sh in shared)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 7,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Color(sh.entry.colorValue)
                                                .withValues(alpha: 0.2),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            '${sh.schedule.ownerName}: ${sh.entry.label}',
                                            style: TextStyle(
                                              fontFamily: smenaFontFamily,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: Color(sh.entry.colorValue),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _WeekShiftRow extends StatelessWidget {
  const _WeekShiftRow({
    required this.store,
    required this.entry,
    required this.l10n,
    required this.use24h,
    required this.colors,
  });

  final SmenaStore store;
  final ShiftEntry entry;
  final SmenaL10n l10n;
  final bool use24h;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    final tpl = store.templateById(entry.templateId);
    final job = store.jobById(entry.jobId);
    final color = Color(tpl?.colorValue ?? colors.accentBlue.toARGB32());
    final hasCustomTimes =
        entry.customStartMinutes != null || entry.customEndMinutes != null;
    final isAllDay = !hasCustomTimes && (tpl?.isAllDay ?? false);
    final startMin = entry.customStartMinutes ?? tpl?.startMinutes ?? 390;
    final endMin = entry.customEndMinutes ?? tpl?.endMinutes ?? 1110;
    final timeText = isAllDay
        ? l10n.allDay
        : '${ShiftTemplate.formatMinutesOfDay(startMin, use24h)} - ${ShiftTemplate.formatMinutesOfDay(endMin, use24h)}';

    final grossMin = isAllDay
        ? 0
        : (endMin <= startMin ? (1440 - startMin) + endMin : endMin - startMin);
    final breakMin =
        entry.customUnpaidBreakMinutes ?? tpl?.unpaidBreakMinutes ?? 0;
    final netMin = (grossMin - breakMin).clamp(0, 1440);
    final rate = tpl?.hourlyRate ?? job?.defaultHourlyRate ?? 0.0;
    final pay = (tpl?.payType == PayType.fixed
            ? tpl!.fixedPay
            : (netMin / 60.0) * rate) +
        (entry.overtimeMinutes / 60.0) *
            rate *
            (tpl?.overtimeMultiplier ?? 1.5) +
        (tpl?.bonusPerShift ?? 0) +
        entry.extraPay;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(10),
        border: Border(left: BorderSide(color: color, width: 3.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tpl?.name ?? entry.templateId,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  [
                    timeText,
                    if (!isAllDay) l10n.formatDuration(netMin),
                    if (entry.notes.isNotEmpty) entry.notes,
                  ].join(' • '),
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 11.5,
                    color: colors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (pay > 0)
            Text(
              l10n.formatMoney(
                pay,
                job?.currencyCode ?? store.settings.currencyCode,
              ),
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
        ],
      ),
    );
  }
}
