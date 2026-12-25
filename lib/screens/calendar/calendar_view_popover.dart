import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/smena_l10n.dart';
import '../../models/models.dart';
import '../../services/ics_service.dart';
import '../../services/pdf_exporter.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

/// Top-right anchored frosted dark popover matching `inspo/Dropped Image (8).png`.
Future<void> showCalendarViewPopover(
  BuildContext context, {
  required SmenaStore store,
  required int activeYear,
  required int activeMonth,
  VoidCallback? onOpenTemplates,
  VoidCallback? onOpenDisplaySettings,
  VoidCallback? onOpenShare,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.42),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (ctx, anim, secAnim) {
      return CalendarViewPopover(
        store: store,
        activeYear: activeYear,
        activeMonth: activeMonth,
        onOpenTemplates: onOpenTemplates,
        onOpenDisplaySettings: onOpenDisplaySettings,
        onOpenShare: onOpenShare,
      );
    },
    transitionBuilder: (ctx, anim, secAnim, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
          alignment: Alignment.topRight,
          child: child,
        ),
      );
    },
  );
}

class CalendarViewPopover extends StatefulWidget {
  const CalendarViewPopover({
    super.key,
    required this.store,
    required this.activeYear,
    required this.activeMonth,
    this.onOpenTemplates,
    this.onOpenDisplaySettings,
    this.onOpenShare,
  });

  final SmenaStore store;
  final int activeYear;
  final int activeMonth;
  final VoidCallback? onOpenTemplates;
  final VoidCallback? onOpenDisplaySettings;
  final VoidCallback? onOpenShare;

  @override
  State<CalendarViewPopover> createState() => _CalendarViewPopoverState();
}

class _CalendarViewPopoverState extends State<CalendarViewPopover> {
  bool _expanded = false;
  bool _exporting = false;

  void _haptic() {
    if (widget.store.settings.hapticsAndClicksEnabled) {
      HapticFeedback.selectionClick();
    }
  }

  void _selectViewMode(CalendarViewMode mode) {
    _haptic();
    widget.store.setCalendarViewMode(mode);
    Navigator.of(context).pop();
  }

  void _openQuickDisplaySettings(BuildContext context) {
    final store = widget.store;
    final colors = SmenaColors.of(context);
    final l10n = store.l10n;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => ListenableBuilder(
        listenable: store,
        builder: (_, _) {
          final s = store.settings;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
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
                  Text(
                    l10n.isRu ? 'Отображение календаря' : 'Calendar display',
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      l10n.showMonthStatsStrip,
                      style: TextStyle(color: colors.textPrimary),
                    ),
                    value: s.showMonthStatsStrip,
                    onChanged: (v) =>
                        store.updateSettings(s.copyWith(showMonthStatsStrip: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      l10n.showWeekNumbers,
                      style: TextStyle(color: colors.textPrimary),
                    ),
                    value: s.showWeekNumbers,
                    onChanged: (v) =>
                        store.updateSettings(s.copyWith(showWeekNumbers: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      l10n.showEventDots,
                      style: TextStyle(color: colors.textPrimary),
                    ),
                    value: s.showEventDots,
                    onChanged: (v) =>
                        store.updateSettings(s.copyWith(showEventDots: v)),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      l10n.showHolidayMarkers,
                      style: TextStyle(color: colors.textPrimary),
                    ),
                    value: s.showHolidayMarkers,
                    onChanged: (v) =>
                        store.updateSettings(s.copyWith(showHolidayMarkers: v)),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openPrintAndShareSheet(BuildContext parentContext) async {
    final store = widget.store;
    final colors = SmenaColors.of(parentContext);
    final l10n = store.l10n;
    final monthLabel = l10n.formatMonthYear(
      widget.activeYear,
      widget.activeMonth,
    );
    final startKey = DateKeyUtils.monthStartKey(
      widget.activeYear,
      widget.activeMonth,
    );
    final endKey = DateKeyUtils.monthEndKey(
      widget.activeYear,
      widget.activeMonth,
    );

    await showModalBottomSheet<void>(
      context: parentContext,
      backgroundColor: colors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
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
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  l10n.isRu ? 'Распечатать и поделиться' : 'Print & Share',
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  monthLabel,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 13,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colors.shiftDayRed.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.picture_as_pdf_rounded,
                    color: colors.shiftDayRed,
                  ),
                ),
                title: Text(
                  l10n.exportPdf,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  l10n.isRu
                      ? 'Календарь за $monthLabel в PDF'
                      : '$monthLabel calendar PDF',
                  style: TextStyle(color: colors.textSecondary, fontSize: 12),
                ),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  setState(() => _exporting = true);
                  try {
                    final bytes = await PdfExporter.buildMonthPdf(
                      store,
                      widget.activeYear,
                      widget.activeMonth,
                    );
                    final mm = widget.activeMonth.toString().padLeft(2, '0');
                    await PdfExporter.sharePdf(
                      bytes,
                      'smena_${widget.activeYear}_$mm.pdf',
                      subject: 'Smena — $monthLabel',
                    );
                  } finally {
                    if (mounted) setState(() => _exporting = false);
                  }
                },
              ),
              ListTile(
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: colors.accentBlue.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.calendar_today_rounded,
                    color: colors.accentBlue,
                  ),
                ),
                title: Text(
                  l10n.exportIcs,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  l10n.isRu
                      ? 'Экспорт смен за $monthLabel (.ics)'
                      : 'Export $monthLabel shifts (.ics)',
                  style: TextStyle(color: colors.textSecondary, fontSize: 12),
                ),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await IcsService.shareIcs(
                    store,
                    startKey: startKey,
                    endKey: endKey,
                  );
                },
              ),
              if (widget.onOpenShare != null)
                ListTile(
                  leading: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: colors.shiftNightBlue.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.people_outline_rounded,
                      color: colors.shiftNightBlue,
                    ),
                  ),
                  title: Text(
                    l10n.shareMySchedule,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    l10n.isRu
                        ? 'QR-код или файл .smena для коллег'
                        : 'QR code or .smena file for colleagues',
                    style: TextStyle(color: colors.textSecondary, fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(parentContext).pop();
                    widget.onOpenShare?.call();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAddCalendarDialog(BuildContext context) async {
    final store = widget.store;
    final colors = SmenaColors.of(context);
    final l10n = store.l10n;
    final controller = TextEditingController();
    var colorVal = smenaPaletteColors[3].toARGB32();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: colors.surfaceCard,
          title: Text(
            l10n.isRu ? 'Новый календарь' : 'New calendar',
            style: TextStyle(color: colors.textPrimary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                style: TextStyle(color: colors.textPrimary),
                decoration: InputDecoration(
                  hintText: l10n.isRu ? 'Название' : 'Name',
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in smenaPaletteColors.take(8))
                    GestureDetector(
                      onTap: () => setLocal(() => colorVal = c.toARGB32()),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: c,
                          shape: BoxShape.circle,
                          border: colorVal == c.toARGB32()
                              ? Border.all(color: Colors.white, width: 2.5)
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(l10n.add),
            ),
          ],
        ),
      ),
    );

    final name = controller.text.trim();
    controller.dispose();
    if (confirmed == true && name.isNotEmpty) {
      store.addCalendar(
        ExternalCalendar(
          id: '',
          name: name,
          colorValue: colorVal,
          isVisible: true,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final colors = SmenaColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topPad = MediaQuery.of(context).padding.top;
    final maxHeight = MediaQuery.of(context).size.height - topPad - 110;

    return Stack(
      children: [
        Positioned(
          top: topPad + 60,
          right: 14,
          width: 300,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Material(
              color: Colors.transparent,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                  child: Container(
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xCC1E1E22)
                          : Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: isDark
                            ? const Color(0x30FFFFFF)
                            : colors.glassBorder,
                        width: 0.8,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.55 : 0.16,
                          ),
                          blurRadius: 32,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: ListenableBuilder(
                      listenable: store,
                      builder: (_, _) {
                        final l10n = store.l10n;
                        final mode = store.settings.calendarViewMode;
                        final jobs = store.jobs;
                        final calendars = store.calendars;
                        final shared = store.sharedSchedules;
                        final visibleJobs =
                            _expanded ? jobs : jobs.take(3).toList();
                        final visibleCalendars =
                            _expanded ? calendars : calendars.take(3).toList();
                        final dividerColor =
                            isDark ? const Color(0x28FFFFFF) : colors.divider;

                        return SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Header
                              Text(
                                l10n.isRu
                                    ? 'Просмотр календаря'
                                    : 'Calendar view',
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Divider(height: 0.6, color: dividerColor),
                              const SizedBox(height: 14),
                              // 2x2 View Mode Grid matching Dropped Image (8).png
                              Row(
                                children: [
                                  Expanded(
                                    child: _ViewModePill(
                                      label: l10n.viewMonth,
                                      selected: mode == CalendarViewMode.month,
                                      colors: colors,
                                      isDark: isDark,
                                      onTap: () => _selectViewMode(
                                        CalendarViewMode.month,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _ViewModePill(
                                      label: l10n.viewWeek,
                                      selected: mode == CalendarViewMode.week,
                                      colors: colors,
                                      isDark: isDark,
                                      onTap: () => _selectViewMode(
                                        CalendarViewMode.week,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: _ViewModePill(
                                      label: l10n.viewYear,
                                      selected: mode == CalendarViewMode.year,
                                      colors: colors,
                                      isDark: isDark,
                                      onTap: () => _selectViewMode(
                                        CalendarViewMode.year,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _ViewModePill(
                                      label: l10n.isRu
                                          ? 'Повестка дня'
                                          : l10n.viewAgenda,
                                      selected: mode == CalendarViewMode.agenda,
                                      colors: colors,
                                      isDark: isDark,
                                      onTap: () => _selectViewMode(
                                        CalendarViewMode.agenda,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              // Action rows
                              _ActionRow(
                                icon: Icons.brush_outlined,
                                label: l10n.isRu ? 'Настроить' : 'Customize',
                                colors: colors,
                                onTap: () {
                                  _haptic();
                                  if (widget.onOpenDisplaySettings != null) {
                                    Navigator.of(context).pop();
                                    widget.onOpenDisplaySettings!();
                                  } else {
                                    _openQuickDisplaySettings(context);
                                  }
                                },
                              ),
                              const SizedBox(height: 4),
                              _ActionRow(
                                icon: Icons.ios_share_rounded,
                                label: l10n.isRu
                                    ? 'Распечатать и поделить...'
                                    : 'Print & share...',
                                colors: colors,
                                loading: _exporting,
                                onTap: () {
                                  _haptic();
                                  _openPrintAndShareSheet(context);
                                },
                              ),
                              const SizedBox(height: 18),
                              // Мои работы
                              _SectionHeader(
                                title: l10n.isRu ? 'Мои работы' : 'My jobs',
                                colors: colors,
                                isDark: isDark,
                                onAdd: () {
                                  _haptic();
                                  Navigator.of(context).pop();
                                  widget.onOpenTemplates?.call();
                                },
                              ),
                              const SizedBox(height: 8),
                              Divider(height: 0.6, color: dividerColor),
                              for (final job in visibleJobs)
                                _CheckboxRow(
                                  label: job.name,
                                  checked: job.isVisible,
                                  color: Color(job.colorValue),
                                  colors: colors,
                                  isDark: isDark,
                                  onToggle: () {
                                    _haptic();
                                    store.toggleJobVisibility(job.id);
                                  },
                                  onMore: () {
                                    Navigator.of(context).pop();
                                    widget.onOpenTemplates?.call();
                                  },
                                ),
                              const SizedBox(height: 16),
                              // Мои календари
                              _SectionHeader(
                                title: l10n.isRu
                                    ? 'Мои календари'
                                    : 'My calendars',
                                colors: colors,
                                isDark: isDark,
                                onAdd: () {
                                  _haptic();
                                  _showAddCalendarDialog(context);
                                },
                              ),
                              const SizedBox(height: 8),
                              Divider(height: 0.6, color: dividerColor),
                              for (final cal in visibleCalendars)
                                _CheckboxRow(
                                  label: cal.name,
                                  checked: cal.isVisible,
                                  color: Color(cal.colorValue),
                                  colors: colors,
                                  isDark: isDark,
                                  onToggle: () {
                                    _haptic();
                                    store.toggleCalendarVisibility(cal.id);
                                  },
                                ),
                              for (final sh in shared)
                                _CheckboxRow(
                                  label: sh.ownerName,
                                  checked: sh.isVisible,
                                  color: Color(sh.avatarColorValue),
                                  colors: colors,
                                  isDark: isDark,
                                  onToggle: () {
                                    _haptic();
                                    store.toggleSharedScheduleVisibility(sh.id);
                                  },
                                ),
                              if (_expanded) ...[
                                const SizedBox(height: 6),
                                Divider(height: 0.6, color: dividerColor),
                                SwitchListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    l10n.showWeekNumbers,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                  value: store.settings.showWeekNumbers,
                                  onChanged: (v) => store.updateSettings(
                                    store.settings.copyWith(showWeekNumbers: v),
                                  ),
                                ),
                                SwitchListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  title: Text(
                                    l10n.showHolidayMarkers,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                  value: store.settings.showHolidayMarkers,
                                  onChanged: (v) => store.updateSettings(
                                    store.settings.copyWith(
                                      showHolidayMarkers: v,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 18),
                              // Blue pill button matching Dropped Image (8).png
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: colors.accentBlue,
                                    foregroundColor: Colors.white,
                                    shape: const StadiumBorder(),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 13,
                                    ),
                                  ),
                                  onPressed: () {
                                    _haptic();
                                    if (!_expanded) {
                                      setState(() => _expanded = true);
                                    } else {
                                      Navigator.of(context).pop();
                                    }
                                  },
                                  child: Text(
                                    _expanded
                                        ? l10n.done
                                        : (l10n.isRu
                                            ? 'Показать больше'
                                            : 'Show more'),
                                    style: const TextStyle(
                                      fontFamily: smenaFontFamily,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ViewModePill extends StatelessWidget {
  const _ViewModePill({
    required this.label,
    required this.selected,
    required this.colors,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final SmenaColors colors;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected
          ? (isDark ? const Color(0xFF3A3A40) : colors.surfaceElevated)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: smenaFontFamily,
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.label,
    required this.colors,
    required this.onTap,
    this.loading = false,
  });

  final IconData icon;
  final String label;
  final SmenaColors colors;
  final VoidCallback onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: loading ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
        child: Row(
          children: [
            if (loading)
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: colors.textPrimary,
                ),
              )
            else
              Icon(icon, size: 22, color: colors.textPrimary),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.colors,
    required this.isDark,
    required this.onAdd,
  });

  final String title;
  final SmenaColors colors;
  final bool isDark;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: TextStyle(
              fontFamily: smenaFontFamily,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
            ),
          ),
        ),
        InkWell(
          onTap: onAdd,
          customBorder: const CircleBorder(),
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: isDark ? Colors.white : colors.accentBlue,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.add_rounded,
              size: 16,
              color: isDark ? Colors.black : Colors.white,
            ),
          ),
        ),
      ],
    );
  }
}

class _CheckboxRow extends StatelessWidget {
  const _CheckboxRow({
    required this.label,
    required this.checked,
    required this.color,
    required this.colors,
    required this.isDark,
    required this.onToggle,
    this.onMore,
  });

  final String label;
  final bool checked;
  final Color color;
  final SmenaColors colors;
  final bool isDark;
  final VoidCallback onToggle;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: checked
                    ? (isDark ? Colors.white : color)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: checked
                      ? (isDark ? Colors.white : color)
                      : colors.textMuted,
                  width: 1.4,
                ),
              ),
              child: checked
                  ? Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: isDark ? Colors.black : Colors.white,
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 15,
                  color: colors.textPrimary,
                ),
              ),
            ),
            if (onMore != null)
              GestureDetector(
                onTap: onMore,
                child: Icon(
                  Icons.pending_outlined,
                  size: 22,
                  color: colors.textPrimary.withValues(alpha: 0.85),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
