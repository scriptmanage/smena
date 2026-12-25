import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/holidays.dart';
import '../../l10n/smena_l10n.dart';
import '../../models/models.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';
import 'event_editor_modal.dart';
import 'shift_quick_picker.dart';

/// Comprehensive day inspector sheet showing holidays, assigned shifts
/// (with per-day override editor), events, shared colleague schedules,
/// and quick `+ Смена` / `+ Событие` actions.
Future<void> showDayDetailSheet(
  BuildContext context, {
  required SmenaStore store,
  required String dateKey,
  VoidCallback? onOpenTemplates,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.62),
    builder: (ctx) => DayDetailSheet(
      store: store,
      dateKey: dateKey,
      onOpenTemplates: onOpenTemplates,
    ),
  );
}

class DayDetailSheet extends StatelessWidget {
  const DayDetailSheet({
    super.key,
    required this.store,
    required this.dateKey,
    this.onOpenTemplates,
  });

  final SmenaStore store;
  final String dateKey;
  final VoidCallback? onOpenTemplates;

  void _editShiftOverride(BuildContext context, ShiftEntry entry, ShiftTemplate? tpl) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _ShiftOverrideSheet(
        store: store,
        entry: entry,
        template: tpl,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: store,
      builder: (_, _) {
        final l10n = store.l10n;
        final use24h = store.settings.use24HourFormat;
        final shifts = store.shiftsForDate(dateKey, onlyVisibleJobs: true);
        final events = store.eventsForDate(dateKey);
        final shared = store.sharedEntriesForDate(dateKey);
        final holidays = store.settings.showHolidayMarkers
            ? HolidaysData.forDate(
                dateKey,
                store.settings.holidayCountries,
                store.settings.localeCode,
              )
            : const <HolidayItem>[];

        return DraggableScrollableSheet(
          initialChildSize: 0.68,
          minChildSize: 0.4,
          maxChildSize: 0.94,
          expand: false,
          builder: (ctx, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0E0E10) : colors.background,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                border: Border(
                  top: BorderSide(color: colors.glassBorder, width: 0.6),
                ),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 10),
                  Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.textMuted.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 14, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.formatFullDate(dateKey),
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                              ),
                              if (dateKey == DateKeyUtils.todayKey())
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    l10n.today,
                                    style: TextStyle(
                                      fontFamily: smenaFontFamily,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: colors.accentBlue,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: Icon(
                            Icons.close_rounded,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Quick add buttons
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: colors.accentBlue,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: Text(
                              l10n.isRu ? 'Смена' : 'Shift',
                              style: const TextStyle(
                                fontFamily: smenaFontFamily,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: () => showShiftQuickPicker(
                              context,
                              store: store,
                              dateKey: dateKey,
                              onOpenTemplates: onOpenTemplates,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.textPrimary,
                              side: BorderSide(
                                color: colors.glassBorder,
                                width: 1,
                              ),
                              backgroundColor: colors.surfaceCard,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                            ),
                            icon: const Icon(Icons.event_rounded, size: 18),
                            label: Text(
                              l10n.isRu ? 'Событие' : 'Event',
                              style: const TextStyle(
                                fontFamily: smenaFontFamily,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onPressed: () => showEventEditorModal(
                              context,
                              store: store,
                              dateKey: dateKey,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 0.6, color: colors.divider),
                  Expanded(
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      children: [
                        // Holidays
                        if (holidays.isNotEmpty) ...[
                          _GroupTitle(title: l10n.holidays, colors: colors),
                          const SizedBox(height: 8),
                          for (final h in holidays)
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: colors.shiftVacationAmber
                                    .withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: colors.shiftVacationAmber
                                      .withValues(alpha: 0.4),
                                  width: 0.6,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.celebration_rounded,
                                    size: 18,
                                    color: colors.shiftVacationAmber,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      h.name,
                                      style: TextStyle(
                                        fontFamily: smenaFontFamily,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    h.countryCode,
                                    style: TextStyle(
                                      fontFamily: smenaFontFamily,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: colors.shiftVacationAmber,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const SizedBox(height: 12),
                        ],
                        // Shifts
                        _GroupTitle(title: l10n.totalShifts, colors: colors),
                        const SizedBox(height: 8),
                        if (shifts.isEmpty)
                          _EmptyCard(
                            text: l10n.noShiftsThisDay,
                            colors: colors,
                          )
                        else
                          for (final entry in shifts) ...[
                            _ShiftCard(
                              store: store,
                              entry: entry,
                              l10n: l10n,
                              use24h: use24h,
                              colors: colors,
                              onTap: () => _editShiftOverride(
                                context,
                                entry,
                                store.templateById(entry.templateId),
                              ),
                              onDelete: () {
                                if (store.settings.hapticsAndClicksEnabled) {
                                  HapticFeedback.lightImpact();
                                }
                                store.deleteShiftEntry(entry.id);
                              },
                            ),
                            const SizedBox(height: 8),
                          ],
                        const SizedBox(height: 14),
                        // Events
                        _GroupTitle(title: l10n.events, colors: colors),
                        const SizedBox(height: 8),
                        if (events.isEmpty)
                          _EmptyCard(
                            text: l10n.noEventsThisDay,
                            colors: colors,
                          )
                        else
                          for (final evt in events) ...[
                            _EventCard(
                              event: evt,
                              use24h: use24h,
                              l10n: l10n,
                              colors: colors,
                              onTap: () => showEventEditorModal(
                                context,
                                store: store,
                                dateKey: dateKey,
                                existingEvent: evt,
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                        // Shared colleague shifts
                        if (shared.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _GroupTitle(
                            title: l10n.sharedWithMe,
                            colors: colors,
                          ),
                          const SizedBox(height: 8),
                          for (final item in shared)
                            Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surfaceCard,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: colors.glassBorder,
                                  width: 0.6,
                                ),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 14,
                                    backgroundColor: Color(
                                      item.schedule.avatarColorValue,
                                    ),
                                    child: Text(
                                      item.schedule.ownerName.isNotEmpty
                                          ? item.schedule.ownerName[0]
                                              .toUpperCase()
                                          : '?',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.schedule.ownerName,
                                          style: TextStyle(
                                            fontFamily: smenaFontFamily,
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: colors.textPrimary,
                                          ),
                                        ),
                                        Text(
                                          item.entry.isAllDay
                                              ? l10n.allDay
                                              : '${ShiftTemplate.formatMinutesOfDay(item.entry.startMinutes, use24h)} - ${ShiftTemplate.formatMinutesOfDay(item.entry.endMinutes, use24h)}',
                                          style: TextStyle(
                                            fontFamily: smenaFontFamily,
                                            fontSize: 12,
                                            color: colors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Color(item.entry.colorValue),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      item.entry.label,
                                      style: const TextStyle(
                                        fontFamily: smenaFontFamily,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle({required this.title, required this.colors});

  final String title;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    return Text(
      title.toUpperCase(),
      style: TextStyle(
        fontFamily: smenaFontFamily,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.7,
        color: colors.textSecondary,
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.text, required this.colors});

  final String text;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: smenaFontFamily,
          fontSize: 14,
          color: colors.textMuted,
        ),
      ),
    );
  }
}

class _ShiftCard extends StatelessWidget {
  const _ShiftCard({
    required this.store,
    required this.entry,
    required this.l10n,
    required this.use24h,
    required this.colors,
    required this.onTap,
    required this.onDelete,
  });

  final SmenaStore store;
  final ShiftEntry entry;
  final SmenaL10n l10n;
  final bool use24h;
  final SmenaColors colors;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tpl = store.templateById(entry.templateId);
    final job = store.jobById(entry.jobId);
    final badgeColor = Color(tpl?.colorValue ?? colors.accentBlue.toARGB32());
    final hasCustomTimes =
        entry.customStartMinutes != null || entry.customEndMinutes != null;
    final isAllDay = !hasCustomTimes && (tpl?.isAllDay ?? false);
    final startMin = entry.customStartMinutes ?? tpl?.startMinutes ?? 390;
    final endMin = entry.customEndMinutes ?? tpl?.endMinutes ?? 1110;
    final breakMin =
        entry.customUnpaidBreakMinutes ?? tpl?.unpaidBreakMinutes ?? 0;
    final timeRange = isAllDay
        ? l10n.allDay
        : '${ShiftTemplate.formatMinutesOfDay(startMin, use24h)} - ${ShiftTemplate.formatMinutesOfDay(endMin, use24h)}';

    final grossMin = isAllDay
        ? 0
        : (endMin <= startMin ? (1440 - startMin) + endMin : endMin - startMin);
    final netMin = (grossMin - breakMin).clamp(0, 1440);
    final rate = tpl?.hourlyRate ?? job?.defaultHourlyRate ?? 0.0;
    final basePay = tpl?.payType == PayType.fixed
        ? tpl!.fixedPay
        : (netMin / 60.0) * rate;
    final otPay =
        (entry.overtimeMinutes / 60.0) * rate * (tpl?.overtimeMultiplier ?? 1.5);
    final totalPay = basePay + otPay + (tpl?.bonusPerShift ?? 0) + entry.extraPay;

    return Material(
      color: colors.surfaceCard,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 46,
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(width: 12),
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  SmenaIcons.iconFor(tpl?.iconKey ?? 'briefcase'),
                  size: 18,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            tpl?.name ?? entry.templateId,
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (job != null) ...[
                          const SizedBox(width: 6),
                          Text(
                            '• ${job.name}',
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        timeRange,
                        if (!isAllDay) l10n.formatDuration(netMin),
                        if (breakMin > 0) '-${breakMin}m',
                        if (entry.overtimeMinutes > 0)
                          '+${entry.overtimeMinutes}m OT',
                        if (totalPay > 0)
                          l10n.formatMoney(
                            totalPay,
                            job?.currencyCode ?? store.settings.currencyCode,
                          ),
                      ].join(' • '),
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 12,
                        color: colors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (entry.notes.isNotEmpty || entry.location.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          [
                            if (entry.location.isNotEmpty) entry.location,
                            if (entry.notes.isNotEmpty) entry.notes,
                          ].join(' • '),
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 12,
                            color: colors.textMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: colors.textSecondary,
                ),
                tooltip: l10n.delete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({
    required this.event,
    required this.use24h,
    required this.l10n,
    required this.colors,
    required this.onTap,
  });

  final CalendarEvent event;
  final bool use24h;
  final SmenaL10n l10n;
  final SmenaColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Color(event.colorValue);
    return Material(
      color: colors.surfaceCard,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: c, shape: BoxShape.circle),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        event.isAllDay
                            ? l10n.allDay
                            : '${ShiftTemplate.formatMinutesOfDay(event.startMinutes, use24h)} - ${ShiftTemplate.formatMinutesOfDay(event.endMinutes, use24h)}',
                        if (event.location.isNotEmpty) event.location,
                        if (event.recurrence != EventRecurrence.none)
                          l10n.recurrenceLabel(event.recurrence.name),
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
              Icon(
                Icons.chevron_right_rounded,
                color: colors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShiftOverrideSheet extends StatefulWidget {
  const _ShiftOverrideSheet({
    required this.store,
    required this.entry,
    required this.template,
  });

  final SmenaStore store;
  final ShiftEntry entry;
  final ShiftTemplate? template;

  @override
  State<_ShiftOverrideSheet> createState() => _ShiftOverrideSheetState();
}

class _ShiftOverrideSheetState extends State<_ShiftOverrideSheet> {
  int? _customStart;
  int? _customEnd;
  late TextEditingController _breakController;
  late TextEditingController _overtimeController;
  late TextEditingController _extraPayController;
  late TextEditingController _notesController;
  late TextEditingController _locationController;

  @override
  void initState() {
    super.initState();
    _customStart = widget.entry.customStartMinutes;
    _customEnd = widget.entry.customEndMinutes;
    _breakController = TextEditingController(
      text: widget.entry.customUnpaidBreakMinutes?.toString() ?? '',
    );
    _overtimeController = TextEditingController(
      text: widget.entry.overtimeMinutes > 0
          ? widget.entry.overtimeMinutes.toString()
          : '',
    );
    _extraPayController = TextEditingController(
      text: widget.entry.extraPay > 0
          ? widget.entry.extraPay.toStringAsFixed(0)
          : '',
    );
    _notesController = TextEditingController(text: widget.entry.notes);
    _locationController = TextEditingController(text: widget.entry.location);
  }

  @override
  void dispose() {
    _breakController.dispose();
    _overtimeController.dispose();
    _extraPayController.dispose();
    _notesController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _pickTime({required bool isStart}) async {
    final fallback = isStart
        ? (widget.template?.startMinutes ?? 390)
        : (widget.template?.endMinutes ?? 1110);
    final current = (isStart ? _customStart : _customEnd) ?? fallback;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
    );
    if (picked != null) {
      setState(() {
        final mins = picked.hour * 60 + picked.minute;
        if (isStart) {
          _customStart = mins;
        } else {
          _customEnd = mins;
        }
      });
    }
  }

  void _save() {
    final breakVal = int.tryParse(_breakController.text.trim());
    final otVal = int.tryParse(_overtimeController.text.trim()) ?? 0;
    final extraVal =
        double.tryParse(_extraPayController.text.trim().replaceAll(',', '.')) ??
            0.0;

    final updated = widget.entry.copyWith(
      customStartMinutes: _customStart,
      clearCustomStart: _customStart == null,
      customEndMinutes: _customEnd,
      clearCustomEnd: _customEnd == null,
      customUnpaidBreakMinutes: breakVal,
      clearCustomBreak: breakVal == null,
      overtimeMinutes: otVal < 0 ? 0 : otVal,
      extraPay: extraVal < 0 ? 0.0 : extraVal,
      notes: _notesController.text.trim(),
      location: _locationController.text.trim(),
    );
    widget.store.updateShiftEntry(updated);
    if (widget.store.settings.hapticsAndClicksEnabled) {
      HapticFeedback.lightImpact();
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    final l10n = widget.store.l10n;
    final use24h = widget.store.settings.use24HourFormat;
    final tpl = widget.template;
    final startDisplay = _customStart ?? tpl?.startMinutes ?? 390;
    final endDisplay = _customEnd ?? tpl?.endMinutes ?? 1110;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: colors.surfaceCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.textMuted.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${tpl?.name ?? l10n.editShift} • ${l10n.formatShortDate(widget.entry.dateKey)}',
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        _customStart = null;
                        _customEnd = null;
                        _breakController.clear();
                      }),
                      child: Text(l10n.reset),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: BorderSide(color: colors.glassBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => _pickTime(isStart: true),
                        child: Text(
                          '${l10n.startTime}: ${ShiftTemplate.formatMinutesOfDay(startDisplay, use24h)}',
                          style: TextStyle(color: colors.textPrimary),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          side: BorderSide(color: colors.glassBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => _pickTime(isStart: false),
                        child: Text(
                          '${l10n.endTime}: ${ShiftTemplate.formatMinutesOfDay(endDisplay, use24h)}',
                          style: TextStyle(color: colors.textPrimary),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _breakController,
                        keyboardType: TextInputType.number,
                        style: TextStyle(color: colors.textPrimary),
                        decoration: InputDecoration(
                          labelText: '${l10n.unpaidBreak} (${l10n.minutesShort})',
                          hintText: (tpl?.unpaidBreakMinutes ?? 0).toString(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _overtimeController,
                        keyboardType: TextInputType.number,
                        style: TextStyle(color: colors.textPrimary),
                        decoration: InputDecoration(
                          labelText: '${l10n.overtime} (${l10n.minutesShort})',
                          hintText: '0',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _extraPayController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: TextStyle(color: colors.textPrimary),
                  decoration: InputDecoration(
                    labelText: l10n.extraPay,
                    hintText: '0',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _locationController,
                  style: TextStyle(color: colors.textPrimary),
                  decoration: InputDecoration(labelText: l10n.location),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _notesController,
                  minLines: 2,
                  maxLines: 3,
                  style: TextStyle(color: colors.textPrimary),
                  decoration: InputDecoration(labelText: l10n.notes),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colors.shiftDayRed,
                          side: BorderSide(
                            color: colors.shiftDayRed.withValues(alpha: 0.5),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          widget.store.deleteShiftEntry(widget.entry.id);
                          Navigator.of(context).pop();
                        },
                        child: Text(l10n.delete),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: colors.accentBlue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _save,
                        child: Text(
                          l10n.save,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
