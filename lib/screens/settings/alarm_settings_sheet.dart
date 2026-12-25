import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/smena_l10n.dart';
import '../../services/alarm_service.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

Future<void> showAlarmSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const AlarmSettingsSheet(),
  );
}

class AlarmSettingsSheet extends StatefulWidget {
  const AlarmSettingsSheet({super.key});

  @override
  State<AlarmSettingsSheet> createState() => _AlarmSettingsSheetState();
}

class _AlarmSettingsSheetState extends State<AlarmSettingsSheet> {
  static const List<int> _offsetOptions = [15, 30, 45, 60, 90, 120, 180];
  bool _syncing = false;

  String _formatOffset(int minutes, SmenaL10n l10n) {
    if (minutes >= 60 && minutes % 60 == 0) {
      final h = minutes ~/ 60;
      return l10n.isRu ? 'за $h ч' : '${h}h before';
    }
    if (minutes > 60) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      return l10n.isRu ? 'за $h ч $m мин' : '${h}h ${m}m before';
    }
    return l10n.isRu ? 'за $minutes мин' : '${minutes}m before';
  }

  Future<void> _toggleAlarms(SmenaStore store, bool enabled) async {
    setState(() => _syncing = true);
    try {
      if (enabled) {
        await AlarmService.instance.requestPermissions();
      }
      store.updateSettings(store.settings.copyWith(alarmsEnabled: enabled));
      if (enabled) {
        await AlarmService.instance.syncAlarms(store);
      } else {
        await AlarmService.instance.cancelAll();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              store.l10n.isRu
                  ? 'Не удалось обновить будильники: $e'
                  : 'Could not update alarms: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _setDefaultOffset(SmenaStore store, int minutes) async {
    store.updateSettings(store.settings.copyWith(defaultAlarmMinutes: minutes));
    if (store.settings.alarmsEnabled) {
      try {
        await AlarmService.instance.syncAlarms(store);
      } catch (_) {}
    }
  }

  Future<void> _syncNow(SmenaStore store) async {
    setState(() => _syncing = true);
    final l10n = store.l10n;
    try {
      await AlarmService.instance.requestPermissions();
      await AlarmService.instance.syncAlarms(store);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.isRu ? 'Будильники синхронизированы' : 'Alarms synced',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              l10n.isRu
                  ? 'Ошибка синхронизации: $e'
                  : 'Sync error: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final settings = store.settings;
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final templates = store.activeTemplates;

    final today = DateKeyUtils.todayKey();
    final endHorizon = DateKeyUtils.addDays(today, 30);
    final upcomingCount = store
        .shiftsInRange(today, endHorizon)
        .where((e) {
          final tpl = store.templateById(e.templateId);
          return tpl != null && !tpl.isAllDay;
        })
        .length;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: colors.glassBorder, width: 0.6)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: colors.textMuted.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 14, 20, bottomPad + 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.isRu ? 'Будильники для смен' : 'Shift alarms',
                          style: Theme.of(context).textTheme.titleLarge,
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
                  const SizedBox(height: 8),
                  // Master toggle card
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: colors.glassBorder, width: 0.5),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: colors.shiftDayRed.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.alarm_rounded,
                            size: 20,
                            color: colors.shiftDayRed,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.alarmsEnabled,
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                l10n.isRu
                                    ? 'Ближайшие 30 дн.: $upcomingCount смен'
                                    : 'Next 30 days: $upcomingCount timed shifts',
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 12.5,
                                  color: colors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: settings.alarmsEnabled,
                          activeTrackColor: colors.accentBlue,
                          onChanged: _syncing
                              ? null
                              : (v) => _toggleAlarms(store, v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Text(
                      l10n.defaultAlarmOffset,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: colors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _offsetOptions.map((minutes) {
                      final selected = settings.defaultAlarmMinutes == minutes;
                      return ChoiceChip(
                        label: Text(_formatOffset(minutes, l10n)),
                        selected: selected,
                        selectedColor: colors.accentBlue,
                        backgroundColor:
                            colors.surfaceElevated.withValues(alpha: 0.65),
                        side: BorderSide(
                          color: selected
                              ? colors.accentBlue
                              : colors.glassBorder,
                          width: 0.6,
                        ),
                        labelStyle: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: selected ? Colors.white : colors.textPrimary,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        onSelected: (_) => _setDefaultOffset(store, minutes),
                      );
                    }).toList(),
                  ),
                  if (templates.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: Text(
                        l10n.isRu
                            ? 'По шаблонам смен'
                            : 'Per shift template',
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(16),
                        border:
                            Border.all(color: colors.glassBorder, width: 0.5),
                      ),
                      child: Column(
                        children: List.generate(templates.length, (i) {
                          final tpl = templates[i];
                          final effectiveOffset = tpl.alarmOffsetMinutes ??
                              settings.defaultAlarmMinutes;
                          final subtitle = tpl.isAllDay
                              ? l10n.allDay
                              : tpl.formattedTimeRange(
                                  settings.use24HourFormat,
                                  allDayLabel: l10n.allDay,
                                );

                          return Column(
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 11,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: Color(tpl.colorValue),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            tpl.name,
                                            style: TextStyle(
                                              fontFamily: smenaFontFamily,
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w600,
                                              color: colors.textPrimary,
                                            ),
                                          ),
                                          Text(
                                            subtitle,
                                            style: TextStyle(
                                              fontFamily: smenaFontFamily,
                                              fontSize: 12,
                                              color: colors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      tpl.isAllDay
                                          ? '—'
                                          : _formatOffset(
                                              effectiveOffset,
                                              l10n,
                                            ),
                                      style: TextStyle(
                                        fontFamily: smenaFontFamily,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: tpl.isAllDay
                                            ? colors.textMuted
                                            : colors.accentBlue,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (i < templates.length - 1)
                                Divider(color: colors.divider, indent: 36),
                            ],
                          );
                        }),
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.accentBlue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _syncing || !settings.alarmsEnabled
                        ? null
                        : () => _syncNow(store),
                    icon: _syncing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.sync_rounded, size: 20),
                    label: Text(
                      l10n.isRu
                          ? 'Синхронизировать сейчас'
                          : 'Sync alarms now',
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
