import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/smena_l10n.dart';
import '../../services/pdf_exporter.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';
import 'report_card.dart';
import 'report_editor_sheet.dart';

enum _ReportPeriodMode { week, month, year, custom }

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  _ReportPeriodMode _mode = _ReportPeriodMode.month;
  late String _anchorKey;
  String? _customStartKey;
  String? _customEndKey;

  @override
  void initState() {
    super.initState();
    _anchorKey = DateKeyUtils.todayKey();
  }

  ({String start, String end}) _resolveRange(SmenaStore store) {
    final dt = DateKeyUtils.parseDateKey(_anchorKey);
    return switch (_mode) {
      _ReportPeriodMode.week => (
          start: DateKeyUtils.weekStartKey(
            _anchorKey,
            store.settings.firstDayOfWeek,
          ),
          end: DateKeyUtils.weekEndKey(
            _anchorKey,
            store.settings.firstDayOfWeek,
          ),
        ),
      _ReportPeriodMode.month => (
          start: DateKeyUtils.monthStartKey(dt.year, dt.month),
          end: DateKeyUtils.monthEndKey(dt.year, dt.month),
        ),
      _ReportPeriodMode.year => (
          start: DateKeyUtils.yearStartKey(dt.year),
          end: DateKeyUtils.yearEndKey(dt.year),
        ),
      _ReportPeriodMode.custom => (
          start: _customStartKey ?? DateKeyUtils.monthStartKey(dt.year, dt.month),
          end: _customEndKey ?? DateKeyUtils.monthEndKey(dt.year, dt.month),
        ),
    };
  }

  void _stepPeriod(int direction, SmenaStore store) {
    setState(() {
      switch (_mode) {
        case _ReportPeriodMode.week:
          _anchorKey = DateKeyUtils.addDays(_anchorKey, 7 * direction);
        case _ReportPeriodMode.month:
          _anchorKey = DateKeyUtils.addMonths(_anchorKey, direction);
        case _ReportPeriodMode.year:
          _anchorKey = DateKeyUtils.addMonths(_anchorKey, 12 * direction);
        case _ReportPeriodMode.custom:
          final range = _resolveRange(store);
          final span = DateKeyUtils.daysBetween(range.start, range.end) + 1;
          final delta = span * direction;
          _customStartKey = DateKeyUtils.addDays(range.start, delta);
          _customEndKey = DateKeyUtils.addDays(range.end, delta);
          _anchorKey = _customStartKey!;
      }
    });
  }

  String _formatPeriodSubtitle(
    String startKey,
    String endKey,
    SmenaL10n l10n,
  ) {
    final s = DateKeyUtils.parseDateKey(startKey);
    final e = DateKeyUtils.parseDateKey(endKey);
    final sWd = l10n.weekdayShort(s.weekday);
    final sMon = l10n.monthShort(s.month);
    final eMon = l10n.monthShort(e.month);
    if (l10n.isRu) {
      if (s.year == e.year) {
        return '$sWd, ${s.day} $sMon. - ${e.day} $eMon. ${e.year} г.';
      }
      return '${s.day} $sMon. ${s.year} - ${e.day} $eMon. ${e.year} г.';
    }
    if (s.year == e.year) {
      return '$sWd, $sMon ${s.day} - $eMon ${e.day}, ${e.year}';
    }
    return '$sMon ${s.day}, ${s.year} - $eMon ${e.day}, ${e.year}';
  }

  Future<void> _openPeriodPicker(SmenaStore store) async {
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final picked = await showModalBottomSheet<_ReportPeriodMode>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: colors.surfaceCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: colors.glassBorder, width: 0.5),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.textMuted.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.reportRange,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _PeriodOptionTile(
                icon: Icons.view_week_rounded,
                title: l10n.viewWeek,
                selected: _mode == _ReportPeriodMode.week,
                colors: colors,
                onTap: () => Navigator.of(ctx).pop(_ReportPeriodMode.week),
              ),
              _PeriodOptionTile(
                icon: Icons.calendar_view_month_rounded,
                title: l10n.reportMonth,
                selected: _mode == _ReportPeriodMode.month,
                colors: colors,
                onTap: () => Navigator.of(ctx).pop(_ReportPeriodMode.month),
              ),
              _PeriodOptionTile(
                icon: Icons.calendar_today_rounded,
                title: l10n.reportYear,
                selected: _mode == _ReportPeriodMode.year,
                colors: colors,
                onTap: () => Navigator.of(ctx).pop(_ReportPeriodMode.year),
              ),
              _PeriodOptionTile(
                icon: Icons.date_range_rounded,
                title: l10n.isRu ? 'Свой период' : 'Custom range',
                selected: _mode == _ReportPeriodMode.custom,
                colors: colors,
                onTap: () => Navigator.of(ctx).pop(_ReportPeriodMode.custom),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    if (picked == _ReportPeriodMode.custom) {
      final current = _resolveRange(store);
      final isDark = Theme.of(context).brightness == Brightness.dark;
      final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020),
        lastDate: DateTime(2035),
        initialDateRange: DateTimeRange(
          start: DateKeyUtils.parseDateKey(current.start),
          end: DateKeyUtils.parseDateKey(current.end),
        ),
        builder: (context, child) {
          final base = isDark
              ? SmenaTheme.buildDarkTheme()
              : SmenaTheme.buildLightTheme();
          return Theme(data: base, child: child!);
        },
      );
      if (range != null && mounted) {
        setState(() {
          _mode = _ReportPeriodMode.custom;
          _customStartKey = DateKeyUtils.toDateKey(range.start);
          _customEndKey = DateKeyUtils.toDateKey(range.end);
          _anchorKey = _customStartKey!;
        });
      }
    } else {
      setState(() => _mode = picked);
    }
  }

  Future<void> _exportQuickPdf(
    SmenaStore store,
    PeriodStats stats,
    String subtitle,
  ) async {
    try {
      final bytes = await PdfExporter.buildReportPdf(
        store,
        stats,
        store.l10n.isRu ? 'Сводка смен' : 'Shift Summary',
        subtitle: subtitle,
      );
      await PdfExporter.sharePdf(
        bytes,
        'smena_summary_${stats.startKey}.pdf',
        subject: subtitle,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final range = _resolveRange(store);
    final subtitle = _formatPeriodSubtitle(range.start, range.end, l10n);
    final overallStats = store.computePeriodStats(
      startKey: range.start,
      endKey: range.end,
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Exact header matching Dropped Image (2).png
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 16, 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      l10n.reportsTitle,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 33,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  if (store.reports.isNotEmpty) ...[
                    _FrostedCircleButton(
                      onTap: () => showReportEditorSheet(context),
                      colors: colors,
                      child: Icon(
                        Icons.add_rounded,
                        size: 24,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  _FrostedCircleButton(
                    onTap: () => _openPeriodPicker(store),
                    colors: colors,
                    child: _Calendar31Icon(color: colors.textPrimary),
                  ),
                ],
              ),
            ),

            // Date range subtitle row with < > chevrons
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 16, 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: () => _stepPeriod(-1, store),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.chevron_left_rounded,
                      size: 22,
                      color: colors.textPrimary,
                    ),
                  ),
                  Flexible(
                    child: GestureDetector(
                      onTap: () => _openPeriodPicker(store),
                      child: Text(
                        subtitle,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _stepPeriod(1, store),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.chevron_right_rounded,
                      size: 22,
                      color: colors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),

            // Body
            Expanded(
              child: store.reports.isEmpty
                  ? _buildEmptyState(
                      context,
                      store: store,
                      stats: overallStats,
                      subtitle: subtitle,
                      colors: colors,
                      isDark: isDark,
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                      children: [
                        _QuickSummaryStrip(
                          stats: overallStats,
                          currencyCode: store.settings.currencyCode,
                          l10n: l10n,
                          colors: colors,
                          onExportPdf: () =>
                              _exportQuickPdf(store, overallStats, subtitle),
                        ),
                        const SizedBox(height: 14),
                        ...store.reports.map((report) {
                          final stats = store.computePeriodStats(
                            startKey: range.start,
                            endKey: range.end,
                            jobIds: report.jobIds,
                            templateIds: report.templateIds,
                          );
                          return ReportCard(
                            report: report,
                            stats: stats,
                            periodLabel: subtitle,
                          );
                        }),
                        const SizedBox(height: 4),
                        Center(
                          child: TextButton.icon(
                            onPressed: () => showReportEditorSheet(context),
                            icon: Icon(
                              Icons.add_circle_outline_rounded,
                              color: colors.accentBlue,
                            ),
                            label: Text(
                              l10n.isRu ? 'Добавить отчет' : 'Add report',
                              style: TextStyle(
                                fontFamily: smenaFontFamily,
                                fontWeight: FontWeight.w600,
                                color: colors.accentBlue,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context, {
    required SmenaStore store,
    required PeriodStats stats,
    required String subtitle,
    required SmenaColors colors,
    required bool isDark,
  }) {
    final l10n = store.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
      child: Column(
        children: [
          if (stats.totalShifts > 0)
            _QuickSummaryStrip(
              stats: stats,
              currencyCode: store.settings.currencyCode,
              l10n: l10n,
              colors: colors,
              onExportPdf: () => _exportQuickPdf(store, stats, subtitle),
            ),
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    l10n.isRu ? 'Добавить отчет' : 'Add report',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 28,
                      fontWeight: FontWeight.w400,
                      letterSpacing: -0.3,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 52),
                  // Iconic solid white circular '+' button from Dropped Image (2).png
                  Material(
                    color: isDark ? Colors.white : const Color(0xFF1C1C1E),
                    shape: const CircleBorder(),
                    elevation: isDark ? 0 : 3,
                    child: InkWell(
                      onTap: () => showReportEditorSheet(context),
                      customBorder: const CircleBorder(),
                      child: SizedBox(
                        width: 58,
                        height: 58,
                        child: Icon(
                          Icons.add_rounded,
                          size: 32,
                          color:
                              isDark ? const Color(0xFF1C1C1E) : Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickSummaryStrip extends StatelessWidget {
  const _QuickSummaryStrip({
    required this.stats,
    required this.currencyCode,
    required this.l10n,
    required this.colors,
    required this.onExportPdf,
  });

  final PeriodStats stats;
  final String currencyCode;
  final SmenaL10n l10n;
  final SmenaColors colors;
  final VoidCallback onExportPdf;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.glassBorder, width: 0.6),
      ),
      child: Row(
        children: [
          Expanded(
            child: _MiniMetric(
              label: l10n.totalShifts,
              value: '${stats.totalShifts}',
              colors: colors,
            ),
          ),
          Container(width: 0.5, height: 28, color: colors.divider),
          Expanded(
            child: _MiniMetric(
              label: l10n.totalHours,
              value: l10n.formatHoursDecimal(stats.totalNetHours),
              colors: colors,
            ),
          ),
          Container(width: 0.5, height: 28, color: colors.divider),
          Expanded(
            child: _MiniMetric(
              label: l10n.totalEarnings,
              value: l10n.formatMoney(stats.totalEarnings, currencyCode),
              colors: colors,
            ),
          ),
          const SizedBox(width: 6),
          IconButton(
            onPressed: onExportPdf,
            tooltip: l10n.exportPdf,
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.picture_as_pdf_rounded,
              size: 20,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({
    required this.label,
    required this.value,
    required this.colors,
  });

  final String label;
  final String value;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: smenaFontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: smenaFontFamily,
            fontSize: 11,
            color: colors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _FrostedCircleButton extends StatelessWidget {
  const _FrostedCircleButton({
    required this.onTap,
    required this.colors,
    required this.child,
  });

  final VoidCallback onTap;
  final SmenaColors colors;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: colors.surfaceCard,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: colors.glassBorder, width: 0.7),
          ),
          alignment: Alignment.center,
          child: child,
        ),
      ),
    );
  }
}

class _Calendar31Icon extends StatelessWidget {
  const _Calendar31Icon({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      height: 24,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.calendar_today_outlined, size: 22, color: color),
          Positioned(
            bottom: 3,
            child: Text(
              '31',
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 8.5,
                fontWeight: FontWeight.w700,
                color: color,
                height: 1.0,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PeriodOptionTile extends StatelessWidget {
  const _PeriodOptionTile({
    required this.icon,
    required this.title,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final bool selected;
  final SmenaColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      tileColor: selected
          ? colors.accentBlue.withValues(alpha: 0.14)
          : Colors.transparent,
      leading: Icon(
        icon,
        color: selected ? colors.accentBlue : colors.textSecondary,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontFamily: smenaFontFamily,
          fontSize: 16,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? colors.accentBlue : colors.textPrimary,
        ),
      ),
      trailing: selected
          ? Icon(Icons.check_rounded, color: colors.accentBlue)
          : null,
    );
  }
}
