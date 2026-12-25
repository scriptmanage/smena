import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/holidays.dart';
import '../../l10n/smena_l10n.dart';
import '../../models/models.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';
import 'paint_toolbar.dart';

/// Main month calendar grid faithfully matching `inspo/Dropped Image.png`:
/// rounded `#161618` card, `#1C1C1F` shaded weekend columns, solid `#F2F2F7`
/// vertical pill highlighting today, full-width rounded shift pills, dimmed
/// leading/trailing days from adjacent months, smooth vertical month swiping,
/// and silky tap-to-paint + drag-to-paint finger brush in Paint Mode.
class MonthGridView extends StatefulWidget {
  const MonthGridView({
    super.key,
    required this.store,
    required this.pageController,
    required this.baseYear,
    required this.baseMonth,
    required this.initialPage,
    required this.onPageChanged,
    required this.onDayTap,
    required this.onDayLongPress,
  });

  final SmenaStore store;
  final PageController pageController;
  final int baseYear;
  final int baseMonth;
  final int initialPage;
  final void Function(int year, int month) onPageChanged;
  final ValueChanged<String> onDayTap;
  final ValueChanged<String> onDayLongPress;

  static (int year, int month) yearMonthForPage(
    int baseYear,
    int baseMonth,
    int initialPage,
    int page,
  ) {
    final total = (baseYear * 12 + (baseMonth - 1)) + (page - initialPage);
    return (total ~/ 12, (total % 12) + 1);
  }

  static int pageForYearMonth(
    int baseYear,
    int baseMonth,
    int initialPage,
    int year,
    int month,
  ) {
    final baseTotal = baseYear * 12 + (baseMonth - 1);
    final targetTotal = year * 12 + (month - 1);
    return initialPage + (targetTotal - baseTotal);
  }

  @override
  State<MonthGridView> createState() => _MonthGridViewState();
}

class _MonthGridViewState extends State<MonthGridView> {
  final Set<String> _pulsingKeys = {};
  final Map<String, Timer> _pulseTimers = {};

  @override
  void dispose() {
    for (final t in _pulseTimers.values) {
      t.cancel();
    }
    super.dispose();
  }

  void _triggerPulse(String dateKey) {
    _pulseTimers[dateKey]?.cancel();
    setState(() => _pulsingKeys.add(dateKey));
    _pulseTimers[dateKey] = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      setState(() => _pulsingKeys.remove(dateKey));
    });
  }

  void _paintFeedback() {
    if (widget.store.settings.hapticsAndClicksEnabled) {
      HapticFeedback.selectionClick();
      SystemSound.play(SystemSoundType.click);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final store = widget.store;
    final l10n = store.l10n;
    final firstDay = store.settings.firstDayOfWeek;
    final showWeekNumbers = store.settings.showWeekNumbers;
    final weekdays = l10n.orderedWeekdays(firstDay);

    final cardColor = isDark ? const Color(0xFF161618) : colors.surfaceCard;
    final weekendColor =
        isDark ? const Color(0xFF1C1C1F) : colors.weekendColumn;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Container(
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(
            color: isDark ? const Color(0x14FFFFFF) : colors.glassBorder,
            width: 0.6,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            // Weekday header row pinned cleanly inside top of rounded card
            _WeekdayHeader(
              weekdays: weekdays,
              l10n: l10n,
              colors: colors,
              weekendColor: weekendColor,
              showWeekNumbers: showWeekNumbers,
            ),
            // Vertical PageView (disabled while Paint Mode is active so drags paint!)
            Expanded(
              child: PageView.builder(
                controller: widget.pageController,
                scrollDirection: Axis.vertical,
                physics: store.isPaintMode
                    ? const NeverScrollableScrollPhysics()
                    : const PageScrollPhysics(),
                onPageChanged: (page) {
                  final ym = MonthGridView.yearMonthForPage(
                    widget.baseYear,
                    widget.baseMonth,
                    widget.initialPage,
                    page,
                  );
                  widget.onPageChanged(ym.$1, ym.$2);
                },
                itemBuilder: (_, page) {
                  final ym = MonthGridView.yearMonthForPage(
                    widget.baseYear,
                    widget.baseMonth,
                    widget.initialPage,
                    page,
                  );
                  return _SingleMonthGrid(
                    store: store,
                    year: ym.$1,
                    month: ym.$2,
                    firstDayOfWeek: firstDay,
                    showWeekNumbers: showWeekNumbers,
                    weekendColor: weekendColor,
                    colors: colors,
                    isDark: isDark,
                    pulsingKeys: _pulsingKeys,
                    onDayTap: widget.onDayTap,
                    onDayLongPress: widget.onDayLongPress,
                    onCellPainted: (key) {
                      _paintFeedback();
                      _triggerPulse(key);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader({
    required this.weekdays,
    required this.l10n,
    required this.colors,
    required this.weekendColor,
    required this.showWeekNumbers,
  });

  final List<int> weekdays;
  final SmenaL10n l10n;
  final SmenaColors colors;
  final Color weekendColor;
  final bool showWeekNumbers;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: Row(
        children: [
          if (showWeekNumbers)
            SizedBox(
              width: 24,
              child: Center(
                child: Text(
                  l10n.weekShort,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: colors.textMuted,
                  ),
                ),
              ),
            ),
          for (final wd in weekdays)
            Expanded(
              child: Container(
                height: double.infinity,
                color: (wd == DateTime.saturday || wd == DateTime.sunday)
                    ? weekendColor
                    : Colors.transparent,
                alignment: Alignment.center,
                child: Text(
                  l10n.weekdayShort(wd),
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SingleMonthGrid extends StatefulWidget {
  const _SingleMonthGrid({
    required this.store,
    required this.year,
    required this.month,
    required this.firstDayOfWeek,
    required this.showWeekNumbers,
    required this.weekendColor,
    required this.colors,
    required this.isDark,
    required this.pulsingKeys,
    required this.onDayTap,
    required this.onDayLongPress,
    required this.onCellPainted,
  });

  final SmenaStore store;
  final int year;
  final int month;
  final int firstDayOfWeek;
  final bool showWeekNumbers;
  final Color weekendColor;
  final SmenaColors colors;
  final bool isDark;
  final Set<String> pulsingKeys;
  final ValueChanged<String> onDayTap;
  final ValueChanged<String> onDayLongPress;
  final ValueChanged<String> onCellPainted;

  @override
  State<_SingleMonthGrid> createState() => _SingleMonthGridState();
}

class _SingleMonthGridState extends State<_SingleMonthGrid> {
  final GlobalKey _gridKey = GlobalKey();
  String? _lastPaintedKey;
  late List<String> _dateKeys;
  late int _rowCount;

  static const double _weekNumWidth = 24.0;

  @override
  void initState() {
    super.initState();
    _recomputeMatrix();
  }

  @override
  void didUpdateWidget(covariant _SingleMonthGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.year != widget.year ||
        oldWidget.month != widget.month ||
        oldWidget.firstDayOfWeek != widget.firstDayOfWeek) {
      _recomputeMatrix();
    }
  }

  void _recomputeMatrix() {
    final firstKey = DateKeyUtils.monthStartKey(widget.year, widget.month);
    final gridStart = DateKeyUtils.weekStartKey(firstKey, widget.firstDayOfWeek);
    // 6 rows ensures consistent geometry and natural peeking of next month rows
    _rowCount = 6;
    _dateKeys = List<String>.generate(
      _rowCount * 7,
      (i) => DateKeyUtils.addDays(gridStart, i),
      growable: false,
    );
  }

  String? _hitTestDateKey(Offset globalPosition) {
    final box = _gridKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    final local = box.globalToLocal(globalPosition);
    final leftOffset = widget.showWeekNumbers ? _weekNumWidth : 0.0;
    final gridW = box.size.width - leftOffset;
    final gridH = box.size.height;
    if (gridW <= 0 || gridH <= 0) return null;
    final x = local.dx - leftOffset;
    final y = local.dy;
    if (x < 0 || x >= gridW || y < 0 || y >= gridH) return null;
    final col = ((x / gridW) * 7).floor().clamp(0, 6);
    final row = ((y / gridH) * _rowCount).floor().clamp(0, _rowCount - 1);
    return _dateKeys[row * 7 + col];
  }

  void _handlePaintAt(String key) {
    final brush = widget.store.selectedBrush;
    if (brush == null) return;
    if (brush.isRotation && brush.id != null) {
      // Rotation brush handled on tap via horizon picker, not drag
      return;
    }
    widget.store.paintDate(key);
    widget.onCellPainted(key);
  }

  Future<void> _handleRotationTap(String key) async {
    final brush = widget.store.selectedBrush;
    if (brush == null || !brush.isRotation || brush.id == null) return;
    final pattern = widget.store.rotationById(brush.id!);
    if (pattern == null) return;
    await showRotationHorizonPicker(
      context,
      store: widget.store,
      pattern: pattern,
      startDateKey: key,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final today = DateKeyUtils.todayKey();
    final isPaintMode = store.isPaintMode;
    final showHolidayMarkers = store.settings.showHolidayMarkers;
    final showEventDots = store.settings.showEventDots;
    final weekdays = store.l10n.orderedWeekdays(widget.firstDayOfWeek);

    // Preload holidays map for the active month (+ adjacent months visible in grid)
    final holidayMap = <String, List<HolidayItem>>{};
    if (showHolidayMarkers) {
      final prevYm = widget.month == 1
          ? (widget.year - 1, 12)
          : (widget.year, widget.month - 1);
      final nextYm = widget.month == 12
          ? (widget.year + 1, 1)
          : (widget.year, widget.month + 1);
      for (final ym in [prevYm, (widget.year, widget.month), nextYm]) {
        final map = HolidaysData.forMonth(
          ym.$1,
          ym.$2,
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

    final dividerColor = widget.isDark
        ? const Color(0xFF232326)
        : widget.colors.divider;

    Widget gridContent = Stack(
      key: _gridKey,
      children: [
        // Continuous vertical weekend column shading (exactly like Dropped Image.png!)
        Positioned.fill(
          child: Row(
            children: [
              if (widget.showWeekNumbers) const SizedBox(width: _weekNumWidth),
              for (final wd in weekdays)
                Expanded(
                  child: Container(
                    color: (wd == DateTime.saturday || wd == DateTime.sunday)
                        ? widget.weekendColor
                        : Colors.transparent,
                  ),
                ),
            ],
          ),
        ),
        // Rows of day cells
        Column(
          children: List.generate(_rowCount, (row) {
            final rowStartKey = _dateKeys[row * 7];
            final weekNum = DateKeyUtils.isoWeekNumber(rowStartKey);
            return Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: dividerColor, width: 0.6),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.showWeekNumbers)
                      SizedBox(
                        width: _weekNumWidth,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Align(
                            alignment: Alignment.topCenter,
                            child: Text(
                              '${store.l10n.weekShort}$weekNum',
                              style: TextStyle(
                                fontFamily: smenaFontFamily,
                                fontSize: 8.5,
                                fontWeight: FontWeight.w600,
                                color: widget.colors.textMuted,
                              ),
                            ),
                          ),
                        ),
                      ),
                    for (var col = 0; col < 7; col++)
                      Expanded(
                        child: _DayCell(
                          dateKey: _dateKeys[row * 7 + col],
                          activeYear: widget.year,
                          activeMonth: widget.month,
                          todayKey: today,
                          store: store,
                          colors: widget.colors,
                          isDark: widget.isDark,
                          isPulsing: widget.pulsingKeys
                              .contains(_dateKeys[row * 7 + col]),
                          holidays: holidayMap[_dateKeys[row * 7 + col]] ??
                              const [],
                          showEventDots: showEventDots,
                          isPaintMode: isPaintMode,
                          onTap: isPaintMode
                              ? null
                              : () =>
                                  widget.onDayTap(_dateKeys[row * 7 + col]),
                          onLongPress: isPaintMode
                              ? null
                              : () => widget
                                  .onDayLongPress(_dateKeys[row * 7 + col]),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
        ),
      ],
    );

    if (isPaintMode) {
      gridContent = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          final key = _hitTestDateKey(details.globalPosition);
          if (key == null) return;
          if (store.selectedBrush?.isRotation == true) {
            _handleRotationTap(key);
          } else {
            _handlePaintAt(key);
          }
        },
        onPanStart: (details) {
          if (store.selectedBrush?.isRotation == true) return;
          _lastPaintedKey = null;
          store.beginPaintStroke();
          final key = _hitTestDateKey(details.globalPosition);
          if (key != null) {
            _lastPaintedKey = key;
            _handlePaintAt(key);
          }
        },
        onPanUpdate: (details) {
          if (store.selectedBrush?.isRotation == true) return;
          final key = _hitTestDateKey(details.globalPosition);
          if (key != null && key != _lastPaintedKey) {
            _lastPaintedKey = key;
            _handlePaintAt(key);
          }
        },
        onPanEnd: (_) {
          _lastPaintedKey = null;
          store.endPaintStroke();
        },
        onPanCancel: () {
          _lastPaintedKey = null;
          store.endPaintStroke();
        },
        child: gridContent,
      );
    }

    return gridContent;
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.dateKey,
    required this.activeYear,
    required this.activeMonth,
    required this.todayKey,
    required this.store,
    required this.colors,
    required this.isDark,
    required this.isPulsing,
    required this.holidays,
    required this.showEventDots,
    required this.isPaintMode,
    this.onTap,
    this.onLongPress,
  });

  final String dateKey;
  final int activeYear;
  final int activeMonth;
  final String todayKey;
  final SmenaStore store;
  final SmenaColors colors;
  final bool isDark;
  final bool isPulsing;
  final List<HolidayItem> holidays;
  final bool showEventDots;
  final bool isPaintMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final dt = DateKeyUtils.parseDateKey(dateKey);
    final inMonth = dt.year == activeYear && dt.month == activeMonth;
    final isToday = dateKey == todayKey;
    final shifts = store.shiftsForDate(dateKey, onlyVisibleJobs: true);
    final events = showEventDots ? store.eventsForDate(dateKey) : const [];
    final shared = store.sharedEntriesForDate(dateKey);

    final dayNumColor = isToday
        ? colors.todayText
        : inMonth
            ? colors.textPrimary
            : colors.textMuted.withValues(alpha: 0.5);

    final maxPills = shifts.length > 3 ? 2 : shifts.length;
    final overflowCount = shifts.length > 3 ? shifts.length - 2 : 0;

    final cellBody = AnimatedScale(
      scale: isPulsing ? 0.91 : 1.0,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        margin: isToday
            ? const EdgeInsets.fromLTRB(1.5, 2, 1.5, 2)
            : const EdgeInsets.symmetric(horizontal: 1.5, vertical: 2),
        padding: const EdgeInsets.fromLTRB(1.5, 4, 1.5, 3),
        decoration: BoxDecoration(
          color: isToday
              ? colors.todayFill
              : (isPulsing
                  ? colors.accentBlue.withValues(alpha: 0.22)
                  : Colors.transparent),
          borderRadius: BorderRadius.circular(isToday ? 5 : 6),
        ),
        child: Opacity(
          opacity: inMonth ? 1.0 : 0.34,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Day number + optional holiday dot
              SizedBox(
                height: 20,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Text(
                      '${dt.day}',
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 15,
                        fontWeight: isToday ? FontWeight.w700 : FontWeight.w600,
                        height: 1.0,
                        color: dayNumColor,
                      ),
                    ),
                    if (holidays.isNotEmpty)
                      Positioned(
                        top: 2,
                        right: 4,
                        child: Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: colors.shiftVacationAmber,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 5),
              // Stacked rounded full-width shift pills matching Dropped Image.png
              for (var i = 0; i < maxPills; i++) ...[
                _ShiftPill(
                  template: store.templateById(shifts[i].templateId),
                  fallbackLabel: shifts[i].templateId,
                ),
                const SizedBox(height: 2.5),
              ],
              if (overflowCount > 0)
                Container(
                  height: 15,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isToday
                        ? Colors.black.withValues(alpha: 0.14)
                        : colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '+$overflowCount',
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: isToday ? colors.todayText : colors.textPrimary,
                    ),
                  ),
                ),
              const Spacer(),
              // Event & shared friend mini dots at bottom of cell
              if (events.isNotEmpty || shared.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 1),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final evt in events.take(3))
                        Container(
                          width: 5,
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 1.2),
                          decoration: BoxDecoration(
                            color: Color(evt.colorValue),
                            shape: BoxShape.circle,
                          ),
                        ),
                      for (final sh in shared.take(2))
                        Container(
                          width: 8,
                          height: 3.5,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            color: Color(sh.entry.colorValue),
                            borderRadius: BorderRadius.circular(2),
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

    if (isPaintMode) return cellBody;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: onLongPress,
      child: cellBody,
    );
  }
}

class _ShiftPill extends StatelessWidget {
  const _ShiftPill({
    required this.template,
    required this.fallbackLabel,
  });

  final ShiftTemplate? template;
  final String fallbackLabel;

  @override
  Widget build(BuildContext context) {
    final color = Color(template?.colorValue ?? 0xFF6C8CFF);
    final label = template?.shortLabel ?? fallbackLabel;
    // Choose crisp white or dark text based on background luminance
    final useDarkText = color.computeLuminance() > 0.62;

    return Container(
      height: 19,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(4),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.clip,
        softWrap: false,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontFamily: smenaFontFamily,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          height: 1.0,
          color: useDarkText ? Colors.black : Colors.white,
        ),
      ),
    );
  }
}
