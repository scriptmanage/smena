import 'package:material_ui/material_ui.dart';

import '../../data/holidays.dart';
import '../../l10n/smena_l10n.dart';
import '../../models/models.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';
import 'event_editor_modal.dart';
import 'shift_quick_picker.dart';

/// Chronological agenda list of shifts, events, holidays, and shared schedules
/// starting from the selected month through the next ~60 days.
class AgendaView extends StatelessWidget {
  const AgendaView({
    super.key,
    required this.store,
    required this.year,
    required this.month,
    required this.onDayTap,
    this.onOpenTemplates,
  });

  final SmenaStore store;
  final int year;
  final int month;
  final ValueChanged<String> onDayTap;
  final VoidCallback? onOpenTemplates;

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    final l10n = store.l10n;
    final use24h = store.settings.use24HourFormat;
    final today = DateKeyUtils.todayKey();
    final startKey = DateKeyUtils.monthStartKey(year, month);
    const totalDays = 62;

    final holidayMap = <String, List<HolidayItem>>{};
    if (store.settings.showHolidayMarkers) {
      for (var mOffset = 0; mOffset < 3; mOffset++) {
        final d = DateKeyUtils.parseDateKey(
          DateKeyUtils.addMonths(startKey, mOffset),
        );
        final map = HolidaysData.forMonth(
          d.year,
          d.month,
          store.settings.holidayCountries,
          store.settings.localeCode,
        );
        for (final entry in map.entries) {
          holidayMap
              .putIfAbsent(entry.key, () => <HolidayItem>[])
              .addAll(entry.value);
        }
      }
    }

    final agendaDays = <_AgendaDayData>[];
    for (var i = 0; i < totalDays; i++) {
      final key = DateKeyUtils.addDays(startKey, i);
      final shifts = store.shiftsForDate(key, onlyVisibleJobs: true);
      final events = store.eventsForDate(key);
      final holidays = holidayMap[key] ?? const <HolidayItem>[];
      final shared = store.sharedEntriesForDate(key);
      if (shifts.isNotEmpty ||
          events.isNotEmpty ||
          holidays.isNotEmpty ||
          shared.isNotEmpty) {
        agendaDays.add(
          _AgendaDayData(
            dateKey: key,
            shifts: shifts,
            events: events,
            holidays: holidays,
            shared: shared,
          ),
        );
      }
    }

    if (agendaDays.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.event_note_rounded,
                size: 48,
                color: colors.textMuted,
              ),
              const SizedBox(height: 12),
              Text(
                l10n.isRu
                    ? 'Нет смен и событий в этом периоде'
                    : 'No shifts or events in this period',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                children: [
                  FilledButton.icon(
                    onPressed: () => showShiftQuickPicker(
                      context,
                      store: store,
                      dateKey: today,
                      onOpenTemplates: onOpenTemplates,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(l10n.addShift),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => showEventEditorModal(
                      context,
                      store: store,
                      dateKey: today,
                    ),
                    icon: const Icon(Icons.event_rounded, size: 18),
                    label: Text(l10n.addEvent),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 116),
      itemCount: agendaDays.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (_, idx) {
        final day = agendaDays[idx];
        final isToday = day.dateKey == today;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Date header row
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 4, 6),
              child: Row(
                children: [
                  if (isToday)
                    Container(
                      margin: const EdgeInsets.only(right: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: colors.todayFill,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        l10n.today,
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: colors.todayText,
                        ),
                      ),
                    ),
                  Expanded(
                    child: Text(
                      l10n.formatFullDate(day.dateKey),
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isToday
                            ? colors.textPrimary
                            : colors.textSecondary,
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => showShiftQuickPicker(
                      context,
                      store: store,
                      dateKey: day.dateKey,
                      onOpenTemplates: onOpenTemplates,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.add_circle_outline_rounded,
                        size: 18,
                        color: colors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Card container for all entries on this date
            Material(
              color: colors.surfaceCard,
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => onDayTap(day.dateKey),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final h in day.holidays)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Icon(
                                Icons.celebration_rounded,
                                size: 16,
                                color: colors.shiftVacationAmber,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  h.name,
                                  style: TextStyle(
                                    fontFamily: smenaFontFamily,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: colors.shiftVacationAmber,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      for (final entry in day.shifts) ...[
                        _AgendaShiftItem(
                          store: store,
                          entry: entry,
                          l10n: l10n,
                          use24h: use24h,
                          colors: colors,
                        ),
                      ],
                      for (final evt in day.events)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: Color(evt.colorValue),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  evt.title,
                                  style: TextStyle(
                                    fontFamily: smenaFontFamily,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: colors.textPrimary,
                                  ),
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
                                  fontSize: 12,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      for (final sh in day.shared)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: Color(sh.entry.colorValue),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  '${sh.schedule.ownerName} • ${sh.entry.label}',
                                  style: TextStyle(
                                    fontFamily: smenaFontFamily,
                                    fontSize: 13,
                                    color: colors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AgendaDayData {
  const _AgendaDayData({
    required this.dateKey,
    required this.shifts,
    required this.events,
    required this.holidays,
    required this.shared,
  });

  final String dateKey;
  final List<ShiftEntry> shifts;
  final List<CalendarEvent> events;
  final List<HolidayItem> holidays;
  final List<({SharedSchedule schedule, SharedScheduleEntry entry})> shared;
}

class _AgendaShiftItem extends StatelessWidget {
  const _AgendaShiftItem({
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
    final hasCustom =
        entry.customStartMinutes != null || entry.customEndMinutes != null;
    final isAllDay = !hasCustom && (tpl?.isAllDay ?? false);
    final sMin = entry.customStartMinutes ?? tpl?.startMinutes ?? 390;
    final eMin = entry.customEndMinutes ?? tpl?.endMinutes ?? 1110;
    final timeStr = isAllDay
        ? l10n.allDay
        : '${ShiftTemplate.formatMinutesOfDay(sMin, use24h)} - ${ShiftTemplate.formatMinutesOfDay(eMin, use24h)}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 30,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tpl?.name ?? entry.templateId,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  [
                    if (job != null) job.name,
                    if (entry.location.isNotEmpty) entry.location,
                    if (entry.notes.isNotEmpty) entry.notes,
                  ].join(' • '),
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 12,
                    color: colors.textSecondary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Text(
            timeStr,
            style: TextStyle(
              fontFamily: smenaFontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
