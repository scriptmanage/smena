import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../data/holidays.dart';
import '../l10n/smena_l10n.dart';
import '../models/models.dart';
import '../state/smena_store.dart';

class PdfExporter {
  static pw.Font? _regularFont;
  static pw.Font? _boldFont;

  static Future<pw.ThemeData> _loadTheme() async {
    _regularFont ??= await _loadFont('assets/fonts/SmenaSans-Regular.ttf');
    _boldFont ??= await _loadFont('assets/fonts/SmenaSans-Bold.ttf');
    return pw.ThemeData.withFont(
      base: _regularFont!,
      bold: _boldFont!,
    );
  }

  static Future<pw.Font> _loadFont(String assetPath) async {
    try {
      final data = await rootBundle.load(assetPath);
      return pw.Font.ttf(data);
    } catch (_) {
      final file = File(assetPath);
      final bytes = await file.readAsBytes();
      return pw.Font.ttf(ByteData.sublistView(bytes));
    }
  }

  static PdfColor _solidColor(int argb) {
    return PdfColor.fromInt(0xFF000000 | (argb & 0x00FFFFFF));
  }

  static PdfColor _tintColor(int argb, double factor) {
    final r = (argb >> 16) & 0xFF;
    final g = (argb >> 8) & 0xFF;
    final b = argb & 0xFF;
    final br = (r * factor + 255 * (1 - factor)).round().clamp(0, 255);
    final bg = (g * factor + 255 * (1 - factor)).round().clamp(0, 255);
    final bb = (b * factor + 255 * (1 - factor)).round().clamp(0, 255);
    return PdfColor.fromInt(0xFF000000 | (br << 16) | (bg << 8) | bb);
  }

  static String _sanitizeFileName(String name, {String defaultExt = '.pdf'}) {
    var cleaned = name.trim().replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_');
    cleaned = cleaned.replaceAll(RegExp(r'\s+'), '_');
    if (cleaned.isEmpty) cleaned = 'smena-export';
    if (!cleaned.toLowerCase().endsWith(defaultExt.toLowerCase())) {
      cleaned = '$cleaned$defaultExt';
    }
    return cleaned;
  }

  static Future<Uint8List> buildMonthPdf(
    SmenaStore store,
    int year,
    int month,
  ) async {
    final theme = await _loadTheme();
    final l10n = store.l10n;
    final settings = store.settings;
    final firstDay = settings.firstDayOfWeek;
    final orderedWeekdays = l10n.orderedWeekdays(firstDay);

    final startKey = DateKeyUtils.monthStartKey(year, month);
    final endKey = DateKeyUtils.monthEndKey(year, month);
    final stats = store.computePeriodStats(startKey: startKey, endKey: endKey);
    final monthHolidays = settings.showHolidayMarkers
        ? HolidaysData.forMonth(
            year,
            month,
            settings.holidayCountries,
            settings.localeCode,
          )
        : const <String, List<HolidayItem>>{};

    final gridStartKey = DateKeyUtils.weekStartKey(startKey, firstDay);
    final gridEndKey = DateKeyUtils.weekEndKey(endKey, firstDay);
    final totalDays = DateKeyUtils.daysBetween(gridStartKey, gridEndKey) + 1;
    final weekCount = (totalDays / 7).ceil();

    final pdf = pw.Document(theme: theme);
    final monthTitle = l10n.formatMonthYear(year, month);
    final generatedLabel = DateKeyUtils.todayKey();
    final activeTemplates = store.activeTemplates;

    final borderColor = PdfColor.fromHex('#D5DAE2');
    final weekendBg = PdfColor.fromHex('#F3F5F8');
    final outMonthBg = PdfColor.fromHex('#FAFAFC');
    final headerBg = PdfColor.fromHex('#161B26');
    final mutedText = PdfColor.fromHex('#6B7280');
    final darkText = PdfColor.fromHex('#111827');
    final accentBlue = PdfColor.fromHex('#2563EB');

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(20),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // Header bar
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: pw.BoxDecoration(
                  color: headerBg,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          monthTitle,
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 18,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          '${l10n.appName} • ${l10n.tabCalendar}',
                          style: pw.TextStyle(
                            color: PdfColor.fromHex('#9CA3AF'),
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                    pw.Row(
                      children: [
                        _headerStatChip(
                          l10n.totalShifts,
                          '${stats.totalShifts}',
                        ),
                        pw.SizedBox(width: 10),
                        _headerStatChip(
                          l10n.totalHours,
                          l10n.formatHoursDecimal(stats.totalNetHours),
                        ),
                        pw.SizedBox(width: 10),
                        _headerStatChip(
                          l10n.totalEarnings,
                          l10n.formatMoney(
                            stats.totalEarnings,
                            settings.currencyCode,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 8),

              // Weekday header row
              pw.Row(
                children: [
                  if (settings.showWeekNumbers)
                    pw.Container(
                      width: 24,
                      padding: const pw.EdgeInsets.symmetric(vertical: 4),
                      alignment: pw.Alignment.center,
                      child: pw.Text(
                        l10n.weekShort,
                        style: pw.TextStyle(
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                          color: mutedText,
                        ),
                      ),
                    ),
                  for (final wd in orderedWeekdays)
                    pw.Expanded(
                      child: pw.Container(
                        padding: const pw.EdgeInsets.symmetric(vertical: 4),
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          color: (wd == DateTime.saturday || wd == DateTime.sunday)
                              ? weekendBg
                              : PdfColor.fromHex('#EBEEF2'),
                          border: pw.Border.all(color: borderColor, width: 0.5),
                        ),
                        child: pw.Text(
                          l10n.weekdayShort(wd).toUpperCase(),
                          style: pw.TextStyle(
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                            color: (wd == DateTime.saturday || wd == DateTime.sunday)
                                ? PdfColor.fromHex('#C2410C')
                                : darkText,
                          ),
                        ),
                      ),
                    ),
                ],
              ),

              // Calendar grid rows
              pw.Expanded(
                child: pw.Column(
                  children: List.generate(weekCount, (rowIdx) {
                    final weekStart = DateKeyUtils.addDays(
                      gridStartKey,
                      rowIdx * 7,
                    );
                    final isoWeek = DateKeyUtils.isoWeekNumber(weekStart);

                    return pw.Expanded(
                      child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                        children: [
                          if (settings.showWeekNumbers)
                            pw.Container(
                              width: 24,
                              alignment: pw.Alignment.center,
                              decoration: pw.BoxDecoration(
                                color: outMonthBg,
                                border: pw.Border.all(
                                  color: borderColor,
                                  width: 0.5,
                                ),
                              ),
                              child: pw.Text(
                                '$isoWeek',
                                style: pw.TextStyle(
                                  fontSize: 7.5,
                                  color: mutedText,
                                ),
                              ),
                            ),
                          for (var colIdx = 0; colIdx < 7; colIdx++)
                            () {
                              final dateKey = DateKeyUtils.addDays(
                                weekStart,
                                colIdx,
                              );
                              final dt = DateKeyUtils.parseDateKey(dateKey);
                              final inMonth = dt.month == month && dt.year == year;
                              final isWeekend = dt.weekday == DateTime.saturday ||
                                  dt.weekday == DateTime.sunday;
                              final shifts = store.shiftsForDate(
                                dateKey,
                                onlyVisibleJobs: true,
                              );
                              final holidays = monthHolidays[dateKey] ?? const [];
                              final events = settings.showEventDots
                                  ? store.eventsForDate(dateKey)
                                  : const <CalendarEvent>[];

                              final cellBg = !inMonth
                                  ? outMonthBg
                                  : (isWeekend ? weekendBg : PdfColors.white);

                              return pw.Expanded(
                                child: pw.Container(
                                  padding: const pw.EdgeInsets.all(3.5),
                                  decoration: pw.BoxDecoration(
                                    color: cellBg,
                                    border: pw.Border.all(
                                      color: borderColor,
                                      width: 0.5,
                                    ),
                                  ),
                                  child: pw.Column(
                                    crossAxisAlignment:
                                        pw.CrossAxisAlignment.stretch,
                                    children: [
                                      pw.Row(
                                        mainAxisAlignment:
                                            pw.MainAxisAlignment.spaceBetween,
                                        children: [
                                          pw.Text(
                                            '${dt.day}',
                                            style: pw.TextStyle(
                                              fontSize: 9,
                                              fontWeight: inMonth
                                                  ? pw.FontWeight.bold
                                                  : pw.FontWeight.normal,
                                              color: !inMonth
                                                  ? PdfColor.fromHex('#B0B7C3')
                                                  : (isWeekend
                                                      ? PdfColor.fromHex('#C2410C')
                                                      : darkText),
                                            ),
                                          ),
                                          if (holidays.isNotEmpty)
                                            pw.Container(
                                              width: 5,
                                              height: 5,
                                              decoration: pw.BoxDecoration(
                                                color: PdfColor.fromHex('#DC2626'),
                                                shape: pw.BoxShape.circle,
                                              ),
                                            ),
                                        ],
                                      ),
                                      if (holidays.isNotEmpty && inMonth)
                                        pw.Padding(
                                          padding: const pw.EdgeInsets.only(top: 1),
                                          child: pw.Text(
                                            holidays.first.name,
                                            maxLines: 1,
                                            style: pw.TextStyle(
                                              fontSize: 5.5,
                                              color: PdfColor.fromHex('#DC2626'),
                                            ),
                                          ),
                                        ),
                                      pw.SizedBox(height: 2),
                                      for (final entry in shifts.take(3))
                                        () {
                                          final tpl =
                                              store.templateById(entry.templateId);
                                          if (tpl == null) {
                                            return pw.SizedBox();
                                          }
                                          final hasCustom =
                                              entry.customStartMinutes != null ||
                                                  entry.customEndMinutes != null;
                                          final isAllDay =
                                              !hasCustom && tpl.isAllDay;
                                          final timeText = isAllDay
                                              ? ''
                                              : ShiftTemplate.formatMinutesOfDay(
                                                  entry.customStartMinutes ??
                                                      tpl.startMinutes,
                                                  settings.use24HourFormat,
                                                );
                                          return pw.Container(
                                            margin: const pw.EdgeInsets.only(
                                              bottom: 2,
                                            ),
                                            padding: const pw.EdgeInsets.symmetric(
                                              horizontal: 3.5,
                                              vertical: 2,
                                            ),
                                            decoration: pw.BoxDecoration(
                                              color: _solidColor(tpl.colorValue),
                                              borderRadius:
                                                  const pw.BorderRadius.all(
                                                pw.Radius.circular(3),
                                              ),
                                            ),
                                            child: pw.Row(
                                              mainAxisAlignment:
                                                  pw.MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                pw.Flexible(
                                                  child: pw.Text(
                                                    tpl.shortLabel,
                                                    maxLines: 1,
                                                    style: pw.TextStyle(
                                                      color: PdfColors.white,
                                                      fontSize: 6.5,
                                                      fontWeight:
                                                          pw.FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                if (timeText.isNotEmpty)
                                                  pw.Text(
                                                    timeText,
                                                    style: const pw.TextStyle(
                                                      color: PdfColors.white,
                                                      fontSize: 5.5,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          );
                                        }(),
                                      if (shifts.length > 3)
                                        pw.Text(
                                          '+${shifts.length - 3}',
                                          style: pw.TextStyle(
                                            fontSize: 5.5,
                                            color: accentBlue,
                                            fontWeight: pw.FontWeight.bold,
                                          ),
                                        ),
                                      pw.Spacer(),
                                      if (events.isNotEmpty && inMonth)
                                        pw.Row(
                                          children: [
                                            for (final evt in events.take(3))
                                              pw.Container(
                                                width: 4,
                                                height: 4,
                                                margin: const pw.EdgeInsets.only(
                                                  right: 2,
                                                ),
                                                decoration: pw.BoxDecoration(
                                                  color:
                                                      _solidColor(evt.colorValue),
                                                  shape: pw.BoxShape.circle,
                                                ),
                                              ),
                                            pw.Expanded(
                                              child: pw.Text(
                                                events.first.title,
                                                maxLines: 1,
                                                style: pw.TextStyle(
                                                  fontSize: 5.2,
                                                  color: mutedText,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                    ],
                                  ),
                                ),
                              );
                            }(),
                        ],
                      ),
                    );
                  }),
                ),
              ),

              pw.SizedBox(height: 8),

              // Summary footer & legend
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F3F4F6'),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
                  border: pw.Border.all(color: borderColor, width: 0.5),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: pw.CrossAxisAlignment.center,
                  children: [
                    pw.Expanded(
                      child: pw.Wrap(
                        spacing: 8,
                        runSpacing: 3,
                        children: [
                          for (final tpl in activeTemplates.take(8))
                            () {
                              final stat = stats.perTemplateBreakdown[tpl.id];
                              final countText =
                                  stat != null ? ' (${stat.count})' : '';
                              return pw.Row(
                                mainAxisSize: pw.MainAxisSize.min,
                                children: [
                                  pw.Container(
                                    width: 7,
                                    height: 7,
                                    decoration: pw.BoxDecoration(
                                      color: _solidColor(tpl.colorValue),
                                      borderRadius: const pw.BorderRadius.all(
                                        pw.Radius.circular(2),
                                      ),
                                    ),
                                  ),
                                  pw.SizedBox(width: 3),
                                  pw.Text(
                                    '${tpl.name}$countText',
                                    style: pw.TextStyle(
                                      fontSize: 7,
                                      color: darkText,
                                    ),
                                  ),
                                ],
                              );
                            }(),
                        ],
                      ),
                    ),
                    pw.SizedBox(width: 10),
                    pw.Text(
                      '${l10n.totalShifts}: ${stats.totalShifts}  •  '
                      '${l10n.totalHours}: ${l10n.formatHoursDecimal(stats.totalNetHours)}  •  '
                      '${l10n.totalEarnings}: ${l10n.formatMoney(stats.totalEarnings, settings.currencyCode)}  •  '
                      '$generatedLabel',
                      style: pw.TextStyle(
                        fontSize: 7.5,
                        fontWeight: pw.FontWeight.bold,
                        color: darkText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  static Future<Uint8List> buildYearPdf(SmenaStore store, int year) async {
    final theme = await _loadTheme();
    final l10n = store.l10n;
    final settings = store.settings;
    final firstDay = settings.firstDayOfWeek;
    final orderedWeekdays = l10n.orderedWeekdays(firstDay);

    final stats = store.computePeriodStats(
      startKey: DateKeyUtils.yearStartKey(year),
      endKey: DateKeyUtils.yearEndKey(year),
    );

    final pdf = pw.Document(theme: theme);
    final headerBg = PdfColor.fromHex('#161B26');
    final borderColor = PdfColor.fromHex('#D5DAE2');
    final darkText = PdfColor.fromHex('#111827');
    final mutedText = PdfColor.fromHex('#6B7280');

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(16),
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              // Header
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: pw.BoxDecoration(
                  color: headerBg,
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      '${l10n.appName} — $year',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 16,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Row(
                      children: [
                        _headerStatChip(
                          l10n.totalShifts,
                          '${stats.totalShifts}',
                        ),
                        pw.SizedBox(width: 10),
                        _headerStatChip(
                          l10n.totalHours,
                          l10n.formatHoursDecimal(stats.totalNetHours),
                        ),
                        pw.SizedBox(width: 10),
                        _headerStatChip(
                          l10n.totalEarnings,
                          l10n.formatMoney(
                            stats.totalEarnings,
                            settings.currencyCode,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              pw.SizedBox(height: 8),

              // 3 rows x 4 columns = 12 mini months
              pw.Expanded(
                child: pw.Column(
                  children: List.generate(3, (row) {
                    return pw.Expanded(
                      child: pw.Row(
                        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                        children: List.generate(4, (col) {
                          final m = row * 4 + col + 1;
                          return pw.Expanded(
                            child: pw.Container(
                              margin: pw.EdgeInsets.only(
                                right: col < 3 ? 6 : 0,
                                bottom: row < 2 ? 6 : 0,
                              ),
                              padding: const pw.EdgeInsets.all(5),
                              decoration: pw.BoxDecoration(
                                border: pw.Border.all(
                                  color: borderColor,
                                  width: 0.6,
                                ),
                                borderRadius: const pw.BorderRadius.all(
                                  pw.Radius.circular(4),
                                ),
                              ),
                              child: _buildMiniMonth(
                                store: store,
                                year: year,
                                month: m,
                                firstDay: firstDay,
                                orderedWeekdays: orderedWeekdays,
                                darkText: darkText,
                                mutedText: mutedText,
                              ),
                            ),
                          );
                        }),
                      ),
                    );
                  }),
                ),
              ),

              pw.SizedBox(height: 6),

              // Legend
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: pw.BoxDecoration(
                  color: PdfColor.fromHex('#F3F4F6'),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                ),
                child: pw.Wrap(
                  spacing: 12,
                  runSpacing: 3,
                  children: [
                    for (final tpl in store.activeTemplates)
                      () {
                        final st = stats.perTemplateBreakdown[tpl.id];
                        final countStr = st != null ? ' • ${st.count}' : '';
                        return pw.Row(
                          mainAxisSize: pw.MainAxisSize.min,
                          children: [
                            pw.Container(
                              width: 8,
                              height: 8,
                              decoration: pw.BoxDecoration(
                                color: _solidColor(tpl.colorValue),
                                borderRadius: const pw.BorderRadius.all(
                                  pw.Radius.circular(2),
                                ),
                              ),
                            ),
                            pw.SizedBox(width: 4),
                            pw.Text(
                              '${tpl.name}$countStr',
                              style: pw.TextStyle(fontSize: 7.5, color: darkText),
                            ),
                          ],
                        );
                      }(),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _buildMiniMonth({
    required SmenaStore store,
    required int year,
    required int month,
    required int firstDay,
    required List<int> orderedWeekdays,
    required PdfColor darkText,
    required PdfColor mutedText,
  }) {
    final l10n = store.l10n;
    final startKey = DateKeyUtils.monthStartKey(year, month);
    final firstWd = DateKeyUtils.weekdayOf(startKey);
    final leadingBlanks = (firstWd - firstDay + 7) % 7;
    final daysInM = DateKeyUtils.daysInMonth(year, month);
    final totalCells = leadingBlanks + daysInM;
    final rowCount = (totalCells / 7).ceil();

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Text(
          l10n.monthName(month),
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: pw.FontWeight.bold,
            color: darkText,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Row(
          children: [
            for (final wd in orderedWeekdays)
              pw.Expanded(
                child: pw.Center(
                  child: pw.Text(
                    l10n.weekdayShort(wd),
                    style: pw.TextStyle(
                      fontSize: 5.5,
                      color: (wd == DateTime.saturday || wd == DateTime.sunday)
                          ? PdfColor.fromHex('#C2410C')
                          : mutedText,
                    ),
                  ),
                ),
              ),
          ],
        ),
        pw.SizedBox(height: 1),
        pw.Expanded(
          child: pw.Column(
            children: List.generate(rowCount, (r) {
              return pw.Expanded(
                child: pw.Row(
                  children: List.generate(7, (c) {
                    final cellIdx = r * 7 + c;
                    final day = cellIdx - leadingBlanks + 1;
                    if (day < 1 || day > daysInM) {
                      return pw.Expanded(child: pw.SizedBox());
                    }
                    final dateKey = DateKeyUtils.toDateKey(
                      DateTime.utc(year, month, day),
                    );
                    final shifts = store.shiftsForDate(
                      dateKey,
                      onlyVisibleJobs: true,
                    );
                    ShiftTemplate? primaryTpl;
                    if (shifts.isNotEmpty) {
                      primaryTpl = store.templateById(shifts.first.templateId);
                    }
                    final wd = DateKeyUtils.weekdayOf(dateKey);
                    final isWeekend =
                        wd == DateTime.saturday || wd == DateTime.sunday;

                    return pw.Expanded(
                      child: pw.Container(
                        margin: const pw.EdgeInsets.all(0.8),
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          color: primaryTpl != null
                              ? _solidColor(primaryTpl.colorValue)
                              : (isWeekend
                                  ? PdfColor.fromHex('#F3F4F6')
                                  : PdfColors.white),
                          borderRadius: const pw.BorderRadius.all(
                            pw.Radius.circular(2),
                          ),
                        ),
                        child: pw.Text(
                          '$day',
                          style: pw.TextStyle(
                            fontSize: 6.2,
                            fontWeight: primaryTpl != null
                                ? pw.FontWeight.bold
                                : pw.FontWeight.normal,
                            color: primaryTpl != null
                                ? PdfColors.white
                                : (isWeekend
                                    ? PdfColor.fromHex('#C2410C')
                                    : darkText),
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
    );
  }

  static Future<Uint8List> buildReportPdf(
    SmenaStore store,
    PeriodStats stats,
    String title, {
    String? subtitle,
  }) async {
    final theme = await _loadTheme();
    final l10n = store.l10n;
    final currency = store.settings.currencyCode;

    final pdf = pw.Document(theme: theme);
    final headerBg = PdfColor.fromHex('#161B26');
    final borderColor = PdfColor.fromHex('#D5DAE2');
    final darkText = PdfColor.fromHex('#111827');
    final mutedText = PdfColor.fromHex('#6B7280');

    final tplList = stats.perTemplateBreakdown.values.toList()
      ..sort((a, b) => b.totalEarnings.compareTo(a.totalEarnings));
    final jobList = stats.perJobBreakdown.values.toList()
      ..sort((a, b) => b.totalEarnings.compareTo(a.totalEarnings));

    final maxTplValue = tplList.fold<double>(
      1.0,
      (m, e) => e.netHours > m ? e.netHours : m,
    );
    final maxTplEarn = tplList.fold<double>(
      1.0,
      (m, e) => e.totalEarnings > m ? e.totalEarnings : m,
    );

    final periodLabel = subtitle ?? '${stats.startKey} — ${stats.endKey}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          // Header
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: headerBg,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(8)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        title,
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        periodLabel,
                        style: pw.TextStyle(
                          color: PdfColor.fromHex('#CBD5E1'),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Text(
                  '${l10n.appName}\n${DateKeyUtils.todayKey()}',
                  textAlign: pw.TextAlign.right,
                  style: pw.TextStyle(
                    color: PdfColor.fromHex('#94A3B8'),
                    fontSize: 8.5,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // KPI cards
          pw.Row(
            children: [
              _kpiCard(
                label: l10n.totalShifts,
                value: '${stats.totalShifts}',
                color: PdfColor.fromHex('#3B82F6'),
              ),
              pw.SizedBox(width: 8),
              _kpiCard(
                label: l10n.totalHours,
                value: l10n.formatHoursDecimal(stats.totalNetHours),
                color: PdfColor.fromHex('#10B981'),
              ),
              pw.SizedBox(width: 8),
              _kpiCard(
                label: l10n.overtime,
                value: l10n.formatHoursDecimal(stats.totalOvertimeHours),
                color: PdfColor.fromHex('#F59E0B'),
              ),
              pw.SizedBox(width: 8),
              _kpiCard(
                label: l10n.totalEarnings,
                value: l10n.formatMoney(stats.totalEarnings, currency),
                color: PdfColor.fromHex('#6366F1'),
              ),
            ],
          ),
          pw.SizedBox(height: 16),

          // Earnings composition bar
          pw.Text(
            '${l10n.totalEarnings} — ${l10n.breakdown}',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: darkText,
            ),
          ),
          pw.SizedBox(height: 6),
          _buildEarningsBar(stats, l10n, currency),
          pw.SizedBox(height: 20),

          // Per-template breakdown table
          pw.Text(
            l10n.segmentShifts,
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: darkText,
            ),
          ),
          pw.SizedBox(height: 6),
          if (tplList.isEmpty)
            pw.Text(
              l10n.noResults,
              style: pw.TextStyle(fontSize: 10, color: mutedText),
            )
          else
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: borderColor, width: 0.6),
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              ),
              child: pw.Column(
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#F3F4F6'),
                      borderRadius: const pw.BorderRadius.vertical(
                        top: pw.Radius.circular(6),
                      ),
                    ),
                    child: pw.Row(
                      children: [
                        pw.Expanded(
                          flex: 3,
                          child: pw.Text(
                            l10n.shiftName,
                            style: pw.TextStyle(
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                              color: darkText,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: 1,
                          child: pw.Text(
                            l10n.totalShifts,
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                              color: darkText,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: 2,
                          child: pw.Text(
                            l10n.totalHours,
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                              color: darkText,
                            ),
                          ),
                        ),
                        pw.Expanded(
                          flex: 2,
                          child: pw.Text(
                            l10n.totalEarnings,
                            textAlign: pw.TextAlign.right,
                            style: pw.TextStyle(
                              fontSize: 8.5,
                              fontWeight: pw.FontWeight.bold,
                              color: darkText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final item in tplList)
                    pw.Container(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: pw.BoxDecoration(
                        border: pw.Border(
                          top: pw.BorderSide(color: borderColor, width: 0.5),
                        ),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                        children: [
                          pw.Row(
                            children: [
                              pw.Expanded(
                                flex: 3,
                                child: pw.Row(
                                  children: [
                                    pw.Container(
                                      width: 9,
                                      height: 9,
                                      decoration: pw.BoxDecoration(
                                        color: _solidColor(item.colorValue),
                                        borderRadius: const pw.BorderRadius.all(
                                          pw.Radius.circular(2),
                                        ),
                                      ),
                                    ),
                                    pw.SizedBox(width: 6),
                                    pw.Flexible(
                                      child: pw.Text(
                                        item.label,
                                        style: pw.TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: pw.FontWeight.bold,
                                          color: darkText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              pw.Expanded(
                                flex: 1,
                                child: pw.Text(
                                  '${item.count}',
                                  textAlign: pw.TextAlign.right,
                                  style: pw.TextStyle(fontSize: 9, color: darkText),
                                ),
                              ),
                              pw.Expanded(
                                flex: 2,
                                child: pw.Text(
                                  l10n.formatHoursDecimal(item.netHours),
                                  textAlign: pw.TextAlign.right,
                                  style: pw.TextStyle(fontSize: 9, color: darkText),
                                ),
                              ),
                              pw.Expanded(
                                flex: 2,
                                child: pw.Text(
                                  l10n.formatMoney(item.totalEarnings, currency),
                                  textAlign: pw.TextAlign.right,
                                  style: pw.TextStyle(
                                    fontSize: 9,
                                    fontWeight: pw.FontWeight.bold,
                                    color: darkText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          pw.SizedBox(height: 4),
                          pw.LayoutBuilder(
                            builder: (ctx, constraints) {
                              final fullWidth = constraints?.maxWidth ?? 400;
                              final ratio = stats.totalEarnings > 0
                                  ? (item.totalEarnings / maxTplEarn)
                                      .clamp(0.0, 1.0)
                                  : (item.netHours / maxTplValue)
                                      .clamp(0.0, 1.0);
                              return pw.Container(
                                height: 5,
                                decoration: pw.BoxDecoration(
                                  color: _tintColor(item.colorValue, 0.14),
                                  borderRadius: const pw.BorderRadius.all(
                                    pw.Radius.circular(2.5),
                                  ),
                                ),
                                alignment: pw.Alignment.centerLeft,
                                child: pw.Container(
                                  width: fullWidth * ratio,
                                  height: 5,
                                  decoration: pw.BoxDecoration(
                                    color: _solidColor(item.colorValue),
                                    borderRadius: const pw.BorderRadius.all(
                                      pw.Radius.circular(2.5),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

          if (jobList.length > 1) ...[
            pw.SizedBox(height: 20),
            pw.Text(
              l10n.segmentJobs,
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: darkText,
              ),
            ),
            pw.SizedBox(height: 6),
            for (final job in jobList)
              pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 5),
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: pw.BoxDecoration(
                  color: _tintColor(job.colorValue, 0.08),
                  border: pw.Border.all(
                    color: _tintColor(job.colorValue, 0.35),
                    width: 0.6,
                  ),
                  borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Row(
                      children: [
                        pw.Container(
                          width: 8,
                          height: 8,
                          decoration: pw.BoxDecoration(
                            color: _solidColor(job.colorValue),
                            shape: pw.BoxShape.circle,
                          ),
                        ),
                        pw.SizedBox(width: 6),
                        pw.Text(
                          job.label,
                          style: pw.TextStyle(
                            fontSize: 9.5,
                            fontWeight: pw.FontWeight.bold,
                            color: darkText,
                          ),
                        ),
                      ],
                    ),
                    pw.Text(
                      '${job.count} ${l10n.shiftsShort}  •  '
                      '${l10n.formatHoursDecimal(job.netHours)}  •  '
                      '${l10n.formatMoney(job.totalEarnings, currency)}',
                      style: pw.TextStyle(fontSize: 9, color: darkText),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _headerStatChip(String label, String value) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: pw.BoxDecoration(
        color: PdfColor.fromHex('#242B3D'),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              color: PdfColor.fromHex('#9CA3AF'),
              fontSize: 6.5,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _kpiCard({
    required String label,
    required String value,
    required PdfColor color,
  }) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: PdfColor.fromHex('#E5E7EB'), width: 0.7),
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
          color: PdfColor.fromHex('#FAFAFC'),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              width: 18,
              height: 3,
              decoration: pw.BoxDecoration(
                color: color,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(1.5)),
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Text(
              label,
              style: pw.TextStyle(
                fontSize: 8,
                color: PdfColor.fromHex('#6B7280'),
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: PdfColor.fromHex('#111827'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _buildEarningsBar(
    PeriodStats stats,
    SmenaL10n l10n,
    String currency,
  ) {
    final total = stats.totalEarnings > 0 ? stats.totalEarnings : 1.0;
    final baseColor = PdfColor.fromHex('#3B82F6');
    final otColor = PdfColor.fromHex('#F59E0B');
    final bonusColor = PdfColor.fromHex('#10B981');

    final baseFlex = ((stats.totalBaseEarnings / total) * 1000).round();
    final otFlex = ((stats.totalOvertimeEarnings / total) * 1000).round();
    final bonusFlex = ((stats.totalBonusEarnings / total) * 1000).round();

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Container(
          height: 12,
          decoration: pw.BoxDecoration(
            color: PdfColor.fromHex('#E5E7EB'),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
          ),
          child: (baseFlex + otFlex + bonusFlex) > 0
              ? pw.Row(
                  children: [
                    if (baseFlex > 0)
                      pw.Expanded(
                        flex: baseFlex,
                        child: pw.Container(color: baseColor),
                      ),
                    if (otFlex > 0)
                      pw.Expanded(
                        flex: otFlex,
                        child: pw.Container(color: otColor),
                      ),
                    if (bonusFlex > 0)
                      pw.Expanded(
                        flex: bonusFlex,
                        child: pw.Container(color: bonusColor),
                      ),
                  ],
                )
              : pw.SizedBox(),
        ),
        pw.SizedBox(height: 6),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            _legendItem(
              baseColor,
              '${l10n.baseEarnings}: ${l10n.formatMoney(stats.totalBaseEarnings, currency)}',
            ),
            _legendItem(
              otColor,
              '${l10n.overtimeEarnings}: ${l10n.formatMoney(stats.totalOvertimeEarnings, currency)}',
            ),
            _legendItem(
              bonusColor,
              '${l10n.bonusEarnings}: ${l10n.formatMoney(stats.totalBonusEarnings, currency)}',
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _legendItem(PdfColor color, String text) {
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Container(
          width: 8,
          height: 8,
          decoration: pw.BoxDecoration(
            color: color,
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2)),
          ),
        ),
        pw.SizedBox(width: 4),
        pw.Text(
          text,
          style: pw.TextStyle(
            fontSize: 8,
            color: PdfColor.fromHex('#374151'),
          ),
        ),
      ],
    );
  }

  static Future<File> saveTempPdf(Uint8List bytes, String fileName) async {
    final dir = await getTemporaryDirectory();
    final safeName = _sanitizeFileName(fileName, defaultExt: '.pdf');
    final file = File('${dir.path}/$safeName');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  static Future<void> sharePdf(
    Uint8List bytes,
    String fileName, {
    String? subject,
  }) async {
    final file = await saveTempPdf(bytes, fileName);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf', name: _sanitizeFileName(fileName))],
      subject: subject,
    );
  }
}
