import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/smena_l10n.dart';
import '../../models/app_settings.dart';
import '../../services/backup_service.dart';
import '../../services/ics_service.dart';
import '../../services/pdf_exporter.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';
import 'about_smena_sheet.dart';
import 'alarm_settings_sheet.dart';
import 'display_settings_sheet.dart';
import 'holidays_settings_sheet.dart';
import 'schedule_import_sheet.dart';
import 'server_sync_sheet.dart';
import 'settings_banner.dart';
import 'widget_settings_sheet.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.onOpenRotations});

  final VoidCallback? onOpenRotations;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;

  void _haptic(SmenaStore store) {
    if (store.settings.hapticsAndClicksEnabled) {
      HapticFeedback.lightImpact();
    }
  }

  void _showSnack(String message, {SnackBarAction? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), action: action),
    );
  }

  Future<void> _runGuarded(
    Future<void> Function() task, {
    required String errorPrefix,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await task();
    } catch (e) {
      _showSnack('$errorPrefix: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportBackup(SmenaStore store) async {
    _haptic(store);
    await _runGuarded(
      () async {
        await BackupService.shareFullBackup(store);
      },
      errorPrefix: store.l10n.isRu ? 'Ошибка экспорта' : 'Export failed',
    );
  }

  Future<void> _importBackup(SmenaStore store) async {
    _haptic(store);
    final l10n = store.l10n;
    await _runGuarded(
      () async {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.any,
          withData: true,
        );
        if (result == null || result.files.isEmpty) return;
        final file = result.files.first;
        String content;
        if (file.bytes != null) {
          content = utf8.decode(file.bytes!, allowMalformed: true);
        } else if (file.path != null) {
          content = await File(file.path!).readAsString();
        } else {
          return;
        }
        final ok = await BackupService.importFullBackupFromJson(store, content);
        if (ok) {
          _showSnack(
            l10n.isRu
                ? 'Резервная копия восстановлена'
                : 'Backup restored successfully',
          );
        } else {
          _showSnack(
            l10n.isRu
                ? 'Неверный формат файла резервной копии'
                : 'Invalid backup file format',
          );
        }
      },
      errorPrefix: l10n.isRu ? 'Ошибка импорта' : 'Import failed',
    );
  }

  Future<void> _exportIcs(SmenaStore store) async {
    _haptic(store);
    await _runGuarded(
      () async {
        await IcsService.shareIcs(store);
      },
      errorPrefix: store.l10n.isRu ? 'Ошибка экспорта ICS' : 'ICS export failed',
    );
  }

  Future<void> _importIcs(SmenaStore store) async {
    _haptic(store);
    final l10n = store.l10n;
    await _runGuarded(
      () async {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.any,
          withData: true,
        );
        if (result == null || result.files.isEmpty) return;
        final file = result.files.first;
        String content;
        if (file.bytes != null) {
          content = utf8.decode(file.bytes!, allowMalformed: true);
        } else if (file.path != null) {
          content = await File(file.path!).readAsString();
        } else {
          return;
        }
        final calendarId = store.calendars.isNotEmpty
            ? store.calendars.first.id
            : 'cal_default';
        final events = IcsService.parseIcsEvents(
          content,
          calendarId: calendarId,
        );
        for (final evt in events) {
          store.addEvent(evt);
        }
        _showSnack(
          l10n.isRu
              ? 'Импортировано событий: ${events.length}'
              : 'Imported events: ${events.length}',
        );
      },
      errorPrefix: l10n.isRu ? 'Ошибка импорта ICS' : 'ICS import failed',
    );
  }

  Future<void> _exportMonthPdf(SmenaStore store) async {
    _haptic(store);
    final l10n = store.l10n;
    await _runGuarded(
      () async {
        final selected = DateKeyUtils.parseDateKey(store.selectedDateKey);
        final bytes = await PdfExporter.buildMonthPdf(
          store,
          selected.year,
          selected.month,
        );
        final m = selected.month.toString().padLeft(2, '0');
        await PdfExporter.sharePdf(
          bytes,
          'smena_${selected.year}_$m.pdf',
          subject: l10n.formatMonthYear(selected.year, selected.month),
        );
      },
      errorPrefix: l10n.isRu ? 'Ошибка создания PDF' : 'PDF export failed',
    );
  }

  Future<void> _exportYearPdf(SmenaStore store) async {
    _haptic(store);
    final l10n = store.l10n;
    await _runGuarded(
      () async {
        final selected = DateKeyUtils.parseDateKey(store.selectedDateKey);
        final bytes = await PdfExporter.buildYearPdf(store, selected.year);
        await PdfExporter.sharePdf(
          bytes,
          'smena_${selected.year}.pdf',
          subject: '${l10n.appName} — ${selected.year}',
        );
      },
      errorPrefix: l10n.isRu ? 'Ошибка создания PDF' : 'PDF export failed',
    );
  }

  Future<void> _pickOption<T>({
    required String title,
    required T currentValue,
    required List<(T value, String label, String? subtitle)> options,
    required ValueChanged<T> onSelected,
  }) async {
    final colors = SmenaColors.of(context);
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final picked = await showModalBottomSheet<T>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: colors.surfaceCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: colors.glassBorder, width: 0.6)),
        ),
        padding: EdgeInsets.fromLTRB(20, 10, 20, bottomPad + 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.textMuted.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(ctx).textTheme.titleLarge),
            const SizedBox(height: 12),
            ...options.map((opt) {
              final selected = opt.$1 == currentValue;
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Material(
                  color: selected
                      ? colors.accentBlue.withValues(alpha: 0.14)
                      : colors.surfaceElevated.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Navigator.of(ctx).pop(opt.$1),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  opt.$2,
                                  style: TextStyle(
                                    fontFamily: smenaFontFamily,
                                    fontSize: 15.5,
                                    fontWeight: selected
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: colors.textPrimary,
                                  ),
                                ),
                                if (opt.$3 != null)
                                  Text(
                                    opt.$3!,
                                    style: TextStyle(
                                      fontFamily: smenaFontFamily,
                                      fontSize: 12,
                                      color: colors.textMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (selected)
                            Icon(
                              Icons.check_rounded,
                              color: colors.accentBlue,
                              size: 22,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
    if (picked != null) onSelected(picked);
  }

  Future<void> _confirmClearAll(SmenaStore store) async {
    _haptic(store);
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.clearAllShifts),
        content: Text(l10n.clearAllConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: colors.shiftDayRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      store.clearAllShifts();
      _showSnack(
        l10n.isRu ? 'Все смены удалены' : 'All shifts cleared',
        action: SnackBarAction(
          label: l10n.undo,
          onPressed: store.undo,
        ),
      );
    }
  }

  String _themeLabel(AppThemeMode mode, SmenaL10n l10n) => switch (mode) {
    AppThemeMode.auto => l10n.isRu ? 'Автоматически' : 'Automatic',
    AppThemeMode.oledDark => l10n.themeOled,
    AppThemeMode.light => l10n.themeLight,
  };

  String _syncSummary(AppSettings settings, SmenaL10n l10n) {
    if (!settings.isSyncConfigured) {
      return l10n.isRu ? 'Не настроен' : 'Not configured';
    }
    final uri = Uri.tryParse(settings.serverUrl);
    final host = (uri != null && uri.host.isNotEmpty)
        ? (uri.hasPort ? '${uri.host}:${uri.port}' : uri.host)
        : settings.serverUrl;
    if (settings.lastSyncedVersion > 0) {
      return '$host • v${settings.lastSyncedVersion}';
    }
    return host;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final settings = store.settings;
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final topPad = MediaQuery.paddingOf(context).top;

    final holidaySummary = !settings.showHolidayMarkers
        ? (l10n.isRu ? 'Выкл' : 'Off')
        : settings.holidayCountries.isEmpty
            ? l10n.none
            : settings.holidayCountries.join(', ');

    final alarmSummary = settings.alarmsEnabled
        ? (l10n.isRu ? 'Включен' : 'On')
        : (l10n.isRu ? 'Выключен' : 'Off');

    return Scaffold(
      backgroundColor: colors.background,
      body: Stack(
        children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, topPad + 14, 16, 120),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Large bold title matching inspo
                    Padding(
                      padding: const EdgeInsets.only(left: 4, bottom: 16),
                      child: Text(
                        l10n.settingsTitle,
                        style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                          fontSize: 34,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.6,
                        ),
                      ),
                    ),

                    // Original editorial banner card
                    SettingsBanner(
                      l10n: l10n,
                      onTap: () {
                        _haptic(store);
                        showAboutSmenaSheet(context);
                      },
                    ),
                    const SizedBox(height: 24),

                    // 0. Server, Sync, Bulk Import & Widgets
                    _SectionHeader(
                      title: l10n.isRu
                          ? 'Сервер и синхронизация'
                          : 'Server & Sync',
                      colors: colors,
                    ),
                    _SettingsGroupCard(
                      colors: colors,
                      children: [
                        _SettingsRow(
                          title: l10n.isRu ? 'Свой сервер' : 'Self-hosted server',
                          subtitle: _syncSummary(settings, l10n),
                          leadingIcon: Icons.cloud_sync_rounded,
                          leadingColor: colors.accentBlue,
                          onTap: () {
                            _haptic(store);
                            showServerSyncSheet(context);
                          },
                        ),
                        _RowDivider(colors: colors),
                        _SettingsRow(
                          title: l10n.isRu
                              ? 'Импорт графика (1–3 года / AI)'
                              : 'Bulk schedule import (AI)',
                          leadingIcon: Icons.auto_awesome_rounded,
                          leadingColor: colors.shiftVacationAmber,
                          onTap: () {
                            _haptic(store);
                            showScheduleImportSheet(context);
                          },
                        ),
                        _RowDivider(colors: colors),
                        _SettingsRow(
                          title: l10n.isRu
                              ? 'Виджеты на рабочий стол'
                              : 'Home screen widgets',
                          leadingIcon: Icons.widgets_rounded,
                          leadingColor: const Color(0xFF00BCD4),
                          onTap: () {
                            _haptic(store);
                            showWidgetSettingsSheet(context);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // 1. Backup section
                    _SectionHeader(
                      title: l10n.isRu ? 'Резервное копирование' : 'Backup',
                      colors: colors,
                    ),
                    _SettingsGroupCard(
                      colors: colors,
                      children: [
                        _SettingsRow(
                          title: l10n.isRu
                              ? 'Экспорт резервной копии (.smena)'
                              : 'Export backup (.smena)',
                          leadingIcon: Icons.cloud_upload_rounded,
                          leadingColor: colors.accentBlue,
                          onTap: () => _exportBackup(store),
                        ),
                        _RowDivider(colors: colors),
                        _SettingsRow(
                          title: l10n.isRu
                              ? 'Импорт резервной копии'
                              : 'Import backup',
                          leadingIcon: Icons.cloud_download_rounded,
                          leadingColor: const Color(0xFF34C759),
                          onTap: () => _importBackup(store),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // 2. Export & Calendar (ALL FREE!)
                    _SectionHeader(
                      title: l10n.isRu
                          ? 'Экспорт и календарь'
                          : 'Export & Calendar',
                      colors: colors,
                    ),
                    _SettingsGroupCard(
                      colors: colors,
                      children: [
                        _SettingsRow(
                          title: l10n.isRu
                              ? 'Экспорт календаря (.ics)'
                              : 'Export calendar (.ics)',
                          onTap: () => _exportIcs(store),
                        ),
                        _RowDivider(colors: colors, indent: 18),
                        _SettingsRow(
                          title: l10n.isRu
                              ? 'Импорт событий (.ics)'
                              : 'Import events (.ics)',
                          onTap: () => _importIcs(store),
                        ),
                        _RowDivider(colors: colors, indent: 18),
                        _SettingsRow(
                          title: l10n.isRu
                              ? 'Экспорт месяца в PDF'
                              : 'Export month to PDF',
                          onTap: () => _exportMonthPdf(store),
                        ),
                        _RowDivider(colors: colors, indent: 18),
                        _SettingsRow(
                          title: l10n.isRu
                              ? 'Экспорт года в PDF'
                              : 'Export year to PDF',
                          onTap: () => _exportYearPdf(store),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // 3. Alarms
                    _SectionHeader(title: l10n.sectionAlarms, colors: colors),
                    _SettingsGroupCard(
                      colors: colors,
                      children: [
                        _SettingsRow(
                          title: l10n.isRu
                              ? 'Будильники для смен'
                              : 'Shift alarms',
                          trailingValue: alarmSummary,
                          onTap: () {
                            _haptic(store);
                            showAlarmSettingsSheet(context);
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // 4. Calendar settings
                    _SectionHeader(title: l10n.sectionCalendar, colors: colors),
                    _SettingsGroupCard(
                      colors: colors,
                      children: [
                        _SettingsRow(
                          title: l10n.holidays,
                          trailingValue: holidaySummary,
                          onTap: () {
                            _haptic(store);
                            showHolidaysSettingsSheet(context);
                          },
                        ),
                        _RowDivider(colors: colors, indent: 18),
                        _SettingsSwitchRow(
                          title: l10n.isRu
                              ? 'Нумерация недель'
                              : 'Week numbers',
                          value: settings.showWeekNumbers,
                          onChanged: (v) {
                            _haptic(store);
                            store.updateSettings(
                              settings.copyWith(showWeekNumbers: v),
                            );
                          },
                        ),
                        _RowDivider(colors: colors, indent: 18),
                        _SettingsRow(
                          title: l10n.isRu
                              ? 'Начало недели'
                              : 'Start of week',
                          trailingValue:
                              l10n.weekdayFull(settings.firstDayOfWeek),
                          onTap: () => _pickOption<int>(
                            title: l10n.isRu
                                ? 'Начало недели'
                                : 'Start of week',
                            currentValue: settings.firstDayOfWeek,
                            options: [
                              (
                                DateTime.monday,
                                l10n.weekdayFull(DateTime.monday),
                                null,
                              ),
                              (
                                DateTime.sunday,
                                l10n.weekdayFull(DateTime.sunday),
                                null,
                              ),
                              (
                                DateTime.saturday,
                                l10n.weekdayFull(DateTime.saturday),
                                null,
                              ),
                            ],
                            onSelected: store.setFirstDayOfWeek,
                          ),
                        ),
                        _RowDivider(colors: colors, indent: 18),
                        _SettingsRow(
                          title: l10n.isRu
                              ? 'Формат времени'
                              : 'Time format',
                          trailingValue: settings.use24HourFormat
                              ? (l10n.isRu ? '24 ч' : '24h')
                              : (l10n.isRu ? '12 ч' : '12h'),
                          onTap: () => _pickOption<bool>(
                            title: l10n.isRu
                                ? 'Формат времени'
                                : 'Time format',
                            currentValue: settings.use24HourFormat,
                            options: [
                              (true, l10n.isRu ? '24 часа' : '24-hour', '19:30'),
                              (false, l10n.isRu ? '12 часов' : '12-hour', '7:30 PM'),
                            ],
                            onSelected: (use24) => store.updateSettings(
                              settings.copyWith(use24HourFormat: use24),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // 5. Preferences
                    _SectionHeader(
                      title: l10n.isRu ? 'Предпочтения' : 'Preferences',
                      colors: colors,
                    ),
                    _SettingsGroupCard(
                      colors: colors,
                      children: [
                        _SettingsRow(
                          title: l10n.isRu
                              ? 'Настройки отображения'
                              : 'Display settings',
                          onTap: () {
                            _haptic(store);
                            showDisplaySettingsSheet(context);
                          },
                        ),
                        _RowDivider(colors: colors, indent: 18),
                        _SettingsRow(
                          title: l10n.isRu ? 'Темный режим' : 'Appearance',
                          trailingValue: _themeLabel(settings.themeMode, l10n),
                          onTap: () => _pickOption<AppThemeMode>(
                            title: l10n.isRu ? 'Темный режим' : 'Appearance',
                            currentValue: settings.themeMode,
                            options: [
                              (
                                AppThemeMode.auto,
                                l10n.isRu ? 'Автоматически' : 'Automatic',
                                l10n.isRu
                                    ? 'Как в системе'
                                    : 'Follow system setting',
                              ),
                              (
                                AppThemeMode.oledDark,
                                l10n.themeOled,
                                l10n.isRu
                                    ? 'Глубокий чёрный фон'
                                    : 'True black OLED background',
                              ),
                              (
                                AppThemeMode.light,
                                l10n.themeLight,
                                null,
                              ),
                            ],
                            onSelected: store.setThemeMode,
                          ),
                        ),
                        _RowDivider(colors: colors, indent: 18),
                        _SettingsRow(
                          title: l10n.currency,
                          trailingValue:
                              '${settings.currencyCode} ${currencySymbol(settings.currencyCode)}',
                          onTap: () => _pickOption<String>(
                            title: l10n.currency,
                            currentValue: settings.currencyCode,
                            options: kCurrencySymbols.entries
                                .map((e) => (e.key, '${e.key} (${e.value})', null))
                                .toList(),
                            onSelected: (code) => store.updateSettings(
                              settings.copyWith(currencyCode: code),
                            ),
                          ),
                        ),
                        _RowDivider(colors: colors, indent: 18),
                        _SettingsRow(
                          title: l10n.language,
                          trailingValue: settings.localeCode == 'en'
                              ? 'English'
                              : 'Русский',
                          onTap: () => _pickOption<String>(
                            title: l10n.language,
                            currentValue: settings.localeCode,
                            options: const [
                              ('ru', 'Русский', 'Russian'),
                              ('en', 'English', 'Английский'),
                            ],
                            onSelected: store.setLocaleCode,
                          ),
                        ),
                        _RowDivider(colors: colors, indent: 18),
                        _SettingsSwitchRow(
                          title: l10n.isRu
                              ? 'Звуки нажатий и вибрация'
                              : 'Sound & haptics',
                          value: settings.hapticsAndClicksEnabled,
                          onChanged: (v) {
                            store.updateSettings(
                              settings.copyWith(hapticsAndClicksEnabled: v),
                            );
                            if (v) HapticFeedback.selectionClick();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // 6. About / Project
                    _SectionHeader(
                      title: l10n.isRu ? 'О проекте' : 'Project',
                      colors: colors,
                    ),
                    _SettingsGroupCard(
                      colors: colors,
                      children: [
                        _SettingsRow(
                          title: l10n.isRu ? 'Чередования' : 'Rotations',
                          onTap: () {
                            _haptic(store);
                            widget.onOpenRotations?.call();
                          },
                        ),
                        _RowDivider(colors: colors, indent: 18),
                        _SettingsRow(
                          title: l10n.isRu
                              ? 'О приложении Smena'
                              : 'About Smena',
                          onTap: () {
                            _haptic(store);
                            showAboutSmenaSheet(context);
                          },
                        ),
                        _RowDivider(colors: colors, indent: 18),
                        _SettingsRow(
                          title: l10n.isRu
                              ? 'Очистить все смены'
                              : 'Clear all shifts',
                          titleColor: colors.shiftDayRed,
                          showChevron: false,
                          onTap: () => _confirmClearAll(store),
                        ),
                      ],
                    ),

                    const SizedBox(height: 28),
                    // Clean Open Source Footer
                    Column(
                      children: [
                        Text(
                          'Smena v1.0.0',
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          l10n.isRu
                              ? 'Open Source • MIT License • Без рекламы и подписок'
                              : 'Open Source • MIT License • No ads or subscriptions',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 12,
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ]),
                ),
              ),
            ],
          ),
          if (_busy)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.32),
                child: const Center(
                  child: CircularProgressIndicator(),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.colors});

  final String title;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 9),
      child: Text(
        title,
        style: TextStyle(
          fontFamily: smenaFontFamily,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: colors.textPrimary,
        ),
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.colors, required this.children});

  final SmenaColors colors;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.glassBorder, width: 0.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider({required this.colors, this.indent = 54});

  final SmenaColors colors;
  final double indent;

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 0.5,
      thickness: 0.5,
      indent: indent,
      color: colors.divider,
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.title,
    this.subtitle,
    this.trailingValue,
    this.leadingIcon,
    this.leadingColor,
    this.titleColor,
    this.showChevron = true,
    this.onTap,
  });

  final String title;
  final String? subtitle;
  final String? trailingValue;
  final IconData? leadingIcon;
  final Color? leadingColor;
  final Color? titleColor;
  final bool showChevron;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            if (leadingIcon != null) ...[
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: (leadingColor ?? colors.accentBlue)
                      .withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  leadingIcon,
                  size: 16,
                  color: leadingColor ?? colors.accentBlue,
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                      color: titleColor ?? colors.textPrimary,
                    ),
                  ),
                  if (subtitle != null && subtitle!.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 12.5,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailingValue != null) ...[
              const SizedBox(width: 10),
              Flexible(
                flex: 0,
                child: Text(
                  trailingValue!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 15,
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
            if (showChevron) ...[
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: colors.textMuted,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 6, 12, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 16,
                fontWeight: FontWeight.w400,
                color: colors.textPrimary,
              ),
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: colors.accentBlue,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
