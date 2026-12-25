import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/smena_l10n.dart';
import '../../models/models.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';
import 'agenda_view.dart';
import 'calendar_search_sheet.dart';
import 'calendar_view_popover.dart';
import 'day_detail_sheet.dart';
import 'month_grid_view.dart';
import 'paint_toolbar.dart';
import 'shift_quick_picker.dart';
import 'week_view.dart';
import 'year_view.dart';

/// Primary Calendar Screen for Smena matching `inspo/Dropped Image.png`.
/// Zero required constructor args — reads `SmenaStore` from `Provider`.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    this.onOpenTemplates,
    this.onOpenDisplaySettings,
    this.onOpenShare,
  });

  final VoidCallback? onOpenTemplates;
  final VoidCallback? onOpenDisplaySettings;
  final VoidCallback? onOpenShare;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  static const int _initialPage = 12000;

  late final int _baseYear;
  late final int _baseMonth;
  late final PageController _pageController;

  late int _displayYear;
  late int _displayMonth;
  late String _weekAnchorKey;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _baseYear = now.year;
    _baseMonth = now.month;
    _displayYear = now.year;
    _displayMonth = now.month;
    _weekAnchorKey = DateKeyUtils.todayKey();
    _pageController = PageController(initialPage: _initialPage);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _jumpToDate(String dateKey) {
    final dt = DateKeyUtils.parseDateKey(dateKey);
    setState(() {
      _displayYear = dt.year;
      _displayMonth = dt.month;
      _weekAnchorKey = dateKey;
    });
    if (_pageController.hasClients) {
      final targetPage = MonthGridView.pageForYearMonth(
        _baseYear,
        _baseMonth,
        _initialPage,
        dt.year,
        dt.month,
      );
      _pageController.animateToPage(
        targetPage,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _shiftMonthBy(int delta) {
    final total = (_displayYear * 12 + (_displayMonth - 1)) + delta;
    final y = total ~/ 12;
    final m = (total % 12) + 1;
    _jumpToDate(DateKeyUtils.monthStartKey(y, m));
  }

  void _jumpToToday() {
    _jumpToDate(DateKeyUtils.todayKey());
  }

  bool get _isViewingCurrentMonth {
    final now = DateTime.now();
    return _displayYear == now.year && _displayMonth == now.month;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final colors = SmenaColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final l10n = store.l10n;
    final viewMode = store.settings.calendarViewMode;
    final isPaintMode = store.isPaintMode;
    final nowYear = DateTime.now().year;

    final headerTitle = viewMode == CalendarViewMode.year
        ? '$_displayYear'
        : l10n.monthName(_displayMonth);
    final showYearSub =
        viewMode != CalendarViewMode.year && _displayYear != nowYear;

    final bottomPadding = MediaQuery.of(context).padding.bottom;
    // Leave breathing room above floating nav bar when not painting
    final fabBottom = bottomPadding + 92;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Header matching inspo/Dropped Image.png
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 16, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Flexible(
                              child: Text(
                                headerTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 34,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.6,
                                  height: 1.05,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            if (showYearSub) ...[
                              const SizedBox(width: 8),
                              Text(
                                '$_displayYear',
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (!_isViewingCurrentMonth && !isPaintMode) ...[
                        _TodayJumpPill(
                          label: l10n.today,
                          colors: colors,
                          isDark: isDark,
                          onTap: () {
                            if (store.settings.hapticsAndClicksEnabled) {
                              HapticFeedback.selectionClick();
                            }
                            _jumpToToday();
                          },
                        ),
                        const SizedBox(width: 8),
                      ],
                      // Frosted glass pill [🔍 | 📅] matching Dropped Image.png
                      _HeaderGlassPill(
                        colors: colors,
                        isDark: isDark,
                        searchTooltip: l10n.search,
                        viewTooltip:
                            l10n.isRu ? 'Вид календаря' : 'Calendar view',
                        onSearch: () async {
                          if (store.settings.hapticsAndClicksEnabled) {
                            HapticFeedback.selectionClick();
                          }
                          final selectedKey = await showCalendarSearchSheet(
                            context,
                            store: store,
                          );
                          if (selectedKey != null && mounted) {
                            store.setSelectedDateKey(selectedKey);
                            _jumpToDate(selectedKey);
                            if (viewMode == CalendarViewMode.year) {
                              store.setCalendarViewMode(CalendarViewMode.month);
                            }
                          }
                        },
                        onViewMenu: () {
                          if (store.settings.hapticsAndClicksEnabled) {
                            HapticFeedback.selectionClick();
                          }
                          showCalendarViewPopover(
                            context,
                            store: store,
                            activeYear: _displayYear,
                            activeMonth: _displayMonth,
                            onOpenTemplates: widget.onOpenTemplates,
                            onOpenDisplaySettings: widget.onOpenDisplaySettings,
                            onOpenShare: widget.onOpenShare,
                          );
                        },
                      ),
                    ],
                  ),
                ),
                // Optional compact month stats strip (replaces the ad slot cleanly — ZERO ads!)
                if ((store.settings.showMonthStatsStrip || isPaintMode) &&
                    viewMode != CalendarViewMode.year)
                  _MonthStatsStrip(
                    store: store,
                    year: _displayYear,
                    month: _displayMonth,
                    colors: colors,
                    isDark: isDark,
                    isPaintMode: isPaintMode,
                    onPrevMonth: viewMode == CalendarViewMode.month
                        ? () => _shiftMonthBy(-1)
                        : null,
                    onNextMonth: viewMode == CalendarViewMode.month
                        ? () => _shiftMonthBy(1)
                        : null,
                  )
                else
                  const SizedBox(height: 4),
                // Active Calendar View
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: switch (viewMode) {
                      CalendarViewMode.month => MonthGridView(
                          key: const ValueKey('month_view'),
                          store: store,
                          pageController: _pageController,
                          baseYear: _baseYear,
                          baseMonth: _baseMonth,
                          initialPage: _initialPage,
                          onPageChanged: (y, m) {
                            setState(() {
                              _displayYear = y;
                              _displayMonth = m;
                            });
                          },
                          onDayTap: (dateKey) {
                            store.setSelectedDateKey(dateKey);
                            showDayDetailSheet(
                              context,
                              store: store,
                              dateKey: dateKey,
                              onOpenTemplates: widget.onOpenTemplates,
                            );
                          },
                          onDayLongPress: (dateKey) {
                            if (store.settings.hapticsAndClicksEnabled) {
                              HapticFeedback.mediumImpact();
                            }
                            store.setSelectedDateKey(dateKey);
                            showShiftQuickPicker(
                              context,
                              store: store,
                              dateKey: dateKey,
                              onOpenTemplates: widget.onOpenTemplates,
                            );
                          },
                        ),
                      CalendarViewMode.week => WeekView(
                          key: const ValueKey('week_view'),
                          store: store,
                          anchorDateKey: _weekAnchorKey,
                          onAnchorChanged: (newAnchor) {
                            final dt = DateKeyUtils.parseDateKey(newAnchor);
                            setState(() {
                              _weekAnchorKey = newAnchor;
                              _displayYear = dt.year;
                              _displayMonth = dt.month;
                            });
                          },
                          onDayTap: (dateKey) {
                            store.setSelectedDateKey(dateKey);
                            showDayDetailSheet(
                              context,
                              store: store,
                              dateKey: dateKey,
                              onOpenTemplates: widget.onOpenTemplates,
                            );
                          },
                          onDayLongPress: (dateKey) {
                            if (store.settings.hapticsAndClicksEnabled) {
                              HapticFeedback.mediumImpact();
                            }
                            store.setSelectedDateKey(dateKey);
                            showShiftQuickPicker(
                              context,
                              store: store,
                              dateKey: dateKey,
                              onOpenTemplates: widget.onOpenTemplates,
                            );
                          },
                        ),
                      CalendarViewMode.year => YearView(
                          key: const ValueKey('year_view'),
                          store: store,
                          year: _displayYear,
                          onYearChanged: (y) =>
                              setState(() => _displayYear = y),
                          onSelectMonth: (y, m) {
                            store.setCalendarViewMode(CalendarViewMode.month);
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) {
                                _jumpToDate(DateKeyUtils.monthStartKey(y, m));
                              }
                            });
                          },
                        ),
                      CalendarViewMode.agenda => AgendaView(
                          key: const ValueKey('agenda_view'),
                          store: store,
                          year: _displayYear,
                          month: _displayMonth,
                          onOpenTemplates: widget.onOpenTemplates,
                          onDayTap: (dateKey) {
                            store.setSelectedDateKey(dateKey);
                            showDayDetailSheet(
                              context,
                              store: store,
                              dateKey: dateKey,
                              onOpenTemplates: widget.onOpenTemplates,
                            );
                          },
                        ),
                    },
                  ),
                ),
              ],
            ),
            // Floating white circular pencil FAB (matches inspo/Dropped Image.png)
            if (!isPaintMode)
              Positioned(
                right: 16,
                bottom: fabBottom,
                child: _PencilPaintFab(
                  colors: colors,
                  isDark: isDark,
                  tooltip: l10n.paintMode,
                  onTap: () {
                    if (store.settings.hapticsAndClicksEnabled) {
                      HapticFeedback.lightImpact();
                    }
                    store.enterPaintMode();
                  },
                ),
              ),
            // Paint Mode bottom floating dock (unmounted when hidden to avoid GPU blur cost)
            Positioned(
              left: 0,
              right: 0,
              bottom: bottomPadding,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, anim) {
                  return FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.35),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  );
                },
                child: isPaintMode
                    ? PaintToolbar(
                        key: const ValueKey('paint_toolbar'),
                        store: store,
                      )
                    : const SizedBox.shrink(key: ValueKey('paint_empty')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderGlassPill extends StatelessWidget {
  const _HeaderGlassPill({
    required this.colors,
    required this.isDark,
    required this.searchTooltip,
    required this.viewTooltip,
    required this.onSearch,
    required this.onViewMenu,
  });

  final SmenaColors colors;
  final bool isDark;
  final String searchTooltip;
  final String viewTooltip;
  final VoidCallback onSearch;
  final VoidCallback onViewMenu;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xCC18181A)
                : Colors.white.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isDark ? const Color(0x2EFFFFFF) : colors.glassBorder,
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: searchTooltip,
                onPressed: onSearch,
                icon: Icon(
                  Icons.search_rounded,
                  size: 22,
                  color: colors.textPrimary,
                ),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: const EdgeInsets.only(left: 4),
              ),
              IconButton(
                tooltip: viewTooltip,
                onPressed: onViewMenu,
                icon: Icon(
                  Icons.calendar_month_outlined,
                  size: 21,
                  color: colors.textPrimary,
                ),
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                padding: const EdgeInsets.only(right: 4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodayJumpPill extends StatelessWidget {
  const _TodayJumpPill({
    required this.label,
    required this.colors,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final SmenaColors colors;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isDark ? const Color(0xFF1F1F23) : colors.surfaceCard,
      shape: StadiumBorder(
        side: BorderSide(color: colors.glassBorder, width: 0.7),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              fontFamily: smenaFontFamily,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthStatsStrip extends StatelessWidget {
  const _MonthStatsStrip({
    required this.store,
    required this.year,
    required this.month,
    required this.colors,
    required this.isDark,
    required this.isPaintMode,
    this.onPrevMonth,
    this.onNextMonth,
  });

  final SmenaStore store;
  final int year;
  final int month;
  final SmenaColors colors;
  final bool isDark;
  final bool isPaintMode;
  final VoidCallback? onPrevMonth;
  final VoidCallback? onNextMonth;

  @override
  Widget build(BuildContext context) {
    final l10n = store.l10n;
    final startKey = DateKeyUtils.monthStartKey(year, month);
    final endKey = DateKeyUtils.monthEndKey(year, month);
    final visibleJobIds = store.jobs
        .where((j) => j.isVisible)
        .map((j) => j.id)
        .toList(growable: false);

    final stats = store.computePeriodStats(
      startKey: startKey,
      endKey: endKey,
      jobIds: visibleJobIds.isEmpty ? null : visibleJobIds,
    );

    final payText = stats.totalEarnings > 0
        ? l10n.formatMoney(stats.totalEarnings, store.settings.currencyCode)
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF141416) : colors.surfaceCard,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isPaintMode
                ? colors.accentBlue.withValues(alpha: 0.6)
                : (isDark ? const Color(0x18FFFFFF) : colors.glassBorder),
            width: isPaintMode ? 1.1 : 0.6,
          ),
        ),
        child: isPaintMode
            ? Row(
                children: [
                  Icon(
                    Icons.brush_rounded,
                    size: 16,
                    color: colors.accentBlue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      store.selectedBrush?.isRotation == true
                          ? (l10n.isRu
                              ? 'Нажмите на день старта'
                              : 'Tap start date')
                          : (l10n.isRu
                              ? 'Нажмите или проведите по дням'
                              : 'Tap or drag across days'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  if (onPrevMonth != null && onNextMonth != null) ...[
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onPrevMonth,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.chevron_left_rounded,
                          size: 20,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onNextMonth,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _StatChip(
                    icon: Icons.event_available_rounded,
                    label: '${stats.totalShifts} ${l10n.shiftsShort}',
                    colors: colors,
                  ),
                  _StatChip(
                    icon: Icons.schedule_rounded,
                    label: l10n.formatHoursDecimal(stats.totalNetHours),
                    colors: colors,
                  ),
                  if (payText != null)
                    _StatChip(
                      icon: Icons.payments_outlined,
                      label: payText,
                      colors: colors,
                      accent: colors.accentBlue,
                    )
                  else
                    _StatChip(
                      icon: Icons.timelapse_rounded,
                      label: stats.totalOvertimeMinutes > 0
                          ? '+${l10n.formatDuration(stats.totalOvertimeMinutes)}'
                          : l10n.monthShort(month),
                      colors: colors,
                    ),
                ],
              ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.icon,
    required this.label,
    required this.colors,
    this.accent,
  });

  final IconData icon;
  final String label;
  final SmenaColors colors;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final c = accent ?? colors.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: c),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontFamily: smenaFontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: colors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _PencilPaintFab extends StatelessWidget {
  const _PencilPaintFab({
    required this.colors,
    required this.isDark,
    required this.tooltip,
    required this.onTap,
  });

  final SmenaColors colors;
  final bool isDark;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: isDark ? Colors.white : colors.accentBlue,
        elevation: 6,
        shadowColor: Colors.black.withValues(alpha: 0.45),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Icon(
              Icons.edit_rounded,
              color: isDark ? Colors.black : Colors.white,
              size: 24,
            ),
          ),
        ),
      ),
    );
  }
}
