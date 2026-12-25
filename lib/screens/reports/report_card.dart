import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/custom_report.dart';
import '../../services/pdf_exporter.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';
import 'report_editor_sheet.dart';

class ReportCard extends StatefulWidget {
  const ReportCard({
    super.key,
    required this.report,
    required this.stats,
    required this.periodLabel,
  });

  final CustomReport report;
  final PeriodStats stats;
  final String periodLabel;

  @override
  State<ReportCard> createState() => _ReportCardState();
}

class _ReportCardState extends State<ReportCard> {
  bool _busy = false;

  String _sanitizeFileName(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^\w\-\.\u0400-\u04FF]+'), '_');
    return cleaned.isEmpty ? 'smena_report' : cleaned;
  }

  Future<void> _exportPdf(SmenaStore store) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final bytes = await PdfExporter.buildReportPdf(
        store,
        widget.stats,
        widget.report.name,
        subtitle: widget.periodLabel,
      );
      final name =
          '${_sanitizeFileName(widget.report.name)}_${widget.stats.startKey}.pdf';
      await PdfExporter.sharePdf(bytes, name, subject: widget.report.name);
    } catch (e) {
      _showSnack(store.l10n.isRu ? 'Ошибка экспорта PDF: $e' : 'PDF error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportCsv(SmenaStore store) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final l10n = store.l10n;
      String csvEscape(String s) => '"${s.replaceAll('"', '""')}"';
      final buf = StringBuffer('\uFEFF'); // UTF-8 BOM for Excel Cyrillic
      buf.writeln(
        [
          l10n.isRu ? 'Отчет' : 'Report',
          csvEscape(widget.report.name),
          csvEscape(widget.periodLabel),
        ].join(','),
      );
      buf.writeln();
      buf.writeln(
        [
          l10n.isRu ? 'Шаблон' : 'Template',
          l10n.isRu ? 'Смены' : 'Shifts',
          l10n.isRu ? 'Часы (нетто)' : 'Net hours',
          l10n.isRu ? 'Перерыв (мин)' : 'Break (min)',
          l10n.isRu ? 'Переработка (ч)' : 'Overtime (h)',
          l10n.isRu ? 'База' : 'Base pay',
          l10n.isRu ? 'Премии' : 'Bonuses',
          l10n.isRu ? 'Итого' : 'Total',
        ].join(','),
      );

      for (final b in widget.stats.perTemplateBreakdown.values) {
        buf.writeln(
          [
            csvEscape(b.label),
            b.count,
            b.netHours.toStringAsFixed(2),
            b.unpaidBreakMinutes,
            b.overtimeHours.toStringAsFixed(2),
            b.baseEarnings.toStringAsFixed(2),
            b.bonusEarnings.toStringAsFixed(2),
            b.totalEarnings.toStringAsFixed(2),
          ].join(','),
        );
      }

      buf.writeln();
      buf.writeln(
        [
          csvEscape(l10n.isRu ? 'ИТОГО' : 'TOTAL'),
          widget.stats.totalShifts,
          widget.stats.totalNetHours.toStringAsFixed(2),
          widget.stats.totalUnpaidBreakMinutes,
          widget.stats.totalOvertimeHours.toStringAsFixed(2),
          widget.stats.totalBaseEarnings.toStringAsFixed(2),
          widget.stats.totalBonusEarnings.toStringAsFixed(2),
          widget.stats.totalEarnings.toStringAsFixed(2),
        ].join(','),
      );

      final dir = await getTemporaryDirectory();
      final fileName =
          '${_sanitizeFileName(widget.report.name)}_${widget.stats.startKey}.csv';
      final file = File('${dir.path}/$fileName');
      await file.writeAsString(buf.toString(), flush: true);

      await Share.shareXFiles(
        [XFile(file.path, name: fileName, mimeType: 'text/csv')],
        subject: widget.report.name,
      );
    } catch (e) {
      _showSnack(store.l10n.isRu ? 'Ошибка экспорта CSV: $e' : 'CSV error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportText(SmenaStore store) async {
    final l10n = store.l10n;
    final currency = store.settings.currencyCode;
    final r = widget.report;
    final s = widget.stats;
    final buf = StringBuffer()
      ..writeln('${r.name} • ${widget.periodLabel}')
      ..writeln('—' * 24);
    if (r.showCount) {
      buf.writeln('${l10n.totalShifts}: ${s.totalShifts}');
    }
    if (r.showHours) {
      buf.writeln('${l10n.totalHours}: ${l10n.formatHoursDecimal(s.totalNetHours)}');
    }
    if (r.showEarnings) {
      buf.writeln(
        '${l10n.totalEarnings}: ${l10n.formatMoney(s.totalEarnings, currency)}',
      );
    }
    if (r.showOvertime && s.totalOvertimeMinutes > 0) {
      buf.writeln(
        '${l10n.overtime}: ${l10n.formatHoursDecimal(s.totalOvertimeHours)} (${l10n.formatMoney(s.totalOvertimeEarnings, currency)})',
      );
    }
    if (r.showBonuses && s.totalBonusEarnings > 0) {
      buf.writeln(
        '${l10n.bonusEarnings}: ${l10n.formatMoney(s.totalBonusEarnings, currency)}',
      );
    }
    if (r.showUnpaidBreaks && s.totalUnpaidBreakMinutes > 0) {
      buf.writeln(
        '${l10n.unpaidBreak}: ${l10n.formatDuration(s.totalUnpaidBreakMinutes)}',
      );
    }
    if (s.perTemplateBreakdown.isNotEmpty) {
      buf.writeln();
      for (final b in s.perTemplateBreakdown.values) {
        buf.writeln(
          '• ${b.label}: ${b.count} ${l10n.shiftsShort}, ${l10n.formatHoursDecimal(b.netHours)}, ${l10n.formatMoney(b.totalEarnings, currency)}',
        );
      }
    }
    await Share.share(buf.toString().trim(), subject: r.name);
  }

  Future<void> _confirmDelete(SmenaStore store) async {
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surfaceCard,
        title: Text(
          l10n.isRu ? 'Удалить отчет?' : 'Delete report?',
          style: TextStyle(color: colors.textPrimary),
        ),
        content: Text(
          widget.report.name,
          style: TextStyle(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: colors.shiftDayRed),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      store.deleteReport(widget.report.id);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final accent = Color(widget.report.colorValue);
    final report = widget.report;
    final stats = widget.stats;
    final currency = store.settings.currencyCode;

    final scopeBadges = <String>[];
    if (report.jobIds.isEmpty) {
      scopeBadges.add(l10n.isRu ? 'Все работы' : 'All jobs');
    } else {
      for (final id in report.jobIds) {
        final job = store.jobById(id);
        if (job != null) scopeBadges.add(job.name);
      }
    }
    if (report.templateIds.isEmpty) {
      scopeBadges.add(l10n.isRu ? 'Все смены' : 'All shifts');
    } else {
      for (final id in report.templateIds) {
        final tpl = store.templateById(id);
        if (tpl != null) scopeBadges.add(tpl.name);
      }
    }

    final tiles = <_StatTileData>[];
    if (report.showHours) {
      tiles.add(
        _StatTileData(
          label: l10n.totalHours,
          value: l10n.formatHoursDecimal(stats.totalNetHours),
          icon: Icons.schedule_rounded,
          color: colors.shiftNightBlue,
        ),
      );
    }
    if (report.showEarnings) {
      tiles.add(
        _StatTileData(
          label: l10n.totalEarnings,
          value: l10n.formatMoney(stats.totalEarnings, currency),
          icon: Icons.payments_rounded,
          color: const Color(0xFF34C759),
        ),
      );
    }
    if (report.showCount) {
      tiles.add(
        _StatTileData(
          label: l10n.totalShifts,
          value: '${stats.totalShifts}',
          icon: Icons.event_available_rounded,
          color: accent,
        ),
      );
    }
    if (report.showOvertime) {
      tiles.add(
        _StatTileData(
          label: l10n.overtime,
          value: l10n.formatHoursDecimal(stats.totalOvertimeHours),
          subValue: stats.totalOvertimeEarnings > 0
              ? l10n.formatMoney(stats.totalOvertimeEarnings, currency)
              : null,
          icon: Icons.more_time_rounded,
          color: colors.shiftVacationAmber,
        ),
      );
    }
    if (report.showBonuses) {
      tiles.add(
        _StatTileData(
          label: l10n.bonusEarnings,
          value: l10n.formatMoney(stats.totalBonusEarnings, currency),
          icon: Icons.star_rounded,
          color: const Color(0xFFAF52DE),
        ),
      );
    }
    if (report.showUnpaidBreaks) {
      tiles.add(
        _StatTileData(
          label: l10n.unpaidBreak,
          value: l10n.formatDuration(stats.totalUnpaidBreakMinutes),
          icon: Icons.free_breakfast_rounded,
          color: colors.textSecondary,
        ),
      );
    }

    final breakdownList = stats.perTemplateBreakdown.values.toList()
      ..sort((a, b) {
        final cmp = b.netMinutes.compareTo(a.netMinutes);
        return cmp != 0 ? cmp : b.count.compareTo(a.count);
      });

    final useHoursForBar = stats.totalNetMinutes > 0;
    final barTotal = useHoursForBar
        ? stats.totalNetMinutes
        : stats.totalShifts;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.glassBorder, width: 0.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Colored accent header
          Container(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accent.withValues(alpha: 0.22),
                  accent.withValues(alpha: 0.04),
                ],
              ),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 28,
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        report.name,
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    if (_busy)
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: accent,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: scopeBadges.map((b) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.background.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: colors.glassBorder,
                          width: 0.5,
                        ),
                      ),
                      child: Text(
                        b,
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: colors.textSecondary,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (tiles.isNotEmpty) ...[
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = tiles.length == 1
                          ? 1
                          : (constraints.maxWidth >= 320 ? 2 : 1);
                      const spacing = 10.0;
                      final tileWidth =
                          (constraints.maxWidth - spacing * (cols - 1)) / cols;
                      return Wrap(
                        spacing: spacing,
                        runSpacing: spacing,
                        children: tiles
                            .map(
                              (t) => SizedBox(
                                width: tileWidth,
                                child: _StatTile(data: t, colors: colors),
                              ),
                            )
                            .toList(),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                ],

                // Horizontal stacked bar chart
                Text(
                  l10n.breakdown,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: colors.textMuted,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 12,
                    width: double.infinity,
                    child: barTotal == 0 || breakdownList.isEmpty
                        ? ColoredBox(color: colors.surfaceElevated)
                        : Row(
                            children: [
                              for (var i = 0; i < breakdownList.length; i++)
                                if ((useHoursForBar
                                        ? breakdownList[i].netMinutes
                                        : breakdownList[i].count) >
                                    0)
                                  Expanded(
                                    flex: useHoursForBar
                                        ? breakdownList[i].netMinutes
                                        : breakdownList[i].count,
                                    child: Container(
                                      margin: EdgeInsets.only(
                                        right: i == breakdownList.length - 1
                                            ? 0
                                            : 2,
                                      ),
                                      color: Color(
                                        breakdownList[i].colorValue,
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                  ),
                ),

                if (breakdownList.isEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    l10n.isRu
                        ? 'Нет смен за выбранный период'
                        : 'No shifts in the selected period',
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 13,
                      color: colors.textMuted,
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  ...breakdownList.map((b) {
                    final share = barTotal > 0
                        ? ((useHoursForBar ? b.netMinutes : b.count) /
                                barTotal *
                                100)
                            .round()
                        : 0;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: Color(b.colorValue),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              b.label,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: smenaFontFamily,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            '×${b.count}',
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 12,
                              color: colors.textMuted,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$share%',
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(b.colorValue),
                            ),
                          ),
                          const SizedBox(width: 10),
                          if (report.showHours)
                            SizedBox(
                              width: 48,
                              child: Text(
                                l10n.formatHoursDecimal(b.netHours),
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 13,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ),
                          if (report.showEarnings) ...[
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 74,
                              child: Text(
                                l10n.formatMoney(b.totalEarnings, currency),
                                textAlign: TextAlign.right,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    );
                  }),
                ],

                const SizedBox(height: 8),
                Divider(height: 0.5, color: colors.divider),
                const SizedBox(height: 10),

                // Action bar
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _ActionPill(
                        icon: Icons.picture_as_pdf_rounded,
                        label: 'PDF',
                        color: colors.shiftDayRed,
                        colors: colors,
                        onTap: () => _exportPdf(store),
                      ),
                      const SizedBox(width: 8),
                      _ActionPill(
                        icon: Icons.table_chart_rounded,
                        label: 'CSV',
                        color: const Color(0xFF34C759),
                        colors: colors,
                        onTap: () => _exportCsv(store),
                      ),
                      const SizedBox(width: 8),
                      _ActionPill(
                        icon: Icons.text_snippet_rounded,
                        label: l10n.isRu ? 'Текст' : 'Text',
                        color: colors.accentBlue,
                        colors: colors,
                        onTap: () => _exportText(store),
                      ),
                      const SizedBox(width: 8),
                      _ActionPill(
                        icon: Icons.edit_rounded,
                        label: l10n.edit,
                        color: colors.textPrimary,
                        colors: colors,
                        onTap: () => showReportEditorSheet(
                          context,
                          existing: report,
                        ),
                      ),
                      const SizedBox(width: 8),
                      _ActionPill(
                        icon: Icons.delete_outline_rounded,
                        label: l10n.delete,
                        color: colors.shiftDayRed,
                        colors: colors,
                        onTap: () => _confirmDelete(store),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTileData {
  const _StatTileData({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.subValue,
  });

  final String label;
  final String value;
  final String? subValue;
  final IconData icon;
  final Color color;
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.data, required this.colors});

  final _StatTileData data;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.glassBorder, width: 0.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(data.icon, size: 14, color: data.color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  data.label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            data.value,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: smenaFontFamily,
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: colors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          if (data.subValue != null)
            Text(
              data.subValue!,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: data.color,
              ),
            ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final SmenaColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: colors.surfaceElevated,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.glassBorder, width: 0.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
