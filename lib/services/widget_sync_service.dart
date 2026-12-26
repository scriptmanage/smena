import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../l10n/smena_l10n.dart';
import '../models/models.dart';
import '../state/smena_store.dart';

const String kWidgetMethodChannel = 'dev.smena.app/widget';

class WidgetSyncService {
  static const MethodChannel _channel = MethodChannel(kWidgetMethodChannel);
  static const int daysBeforeToday = 30;
  static const int daysAfterToday = 120;

  static Map<String, dynamic> buildPayload(
    SmenaStore store, {
    DateTime? now,
  }) {
    final effectiveNow = now ?? DateTime.now();
    final today = DateKeyUtils.toDateKey(effectiveNow);
    final startKey = DateKeyUtils.addDays(today, -daysBeforeToday);
    final endKey = DateKeyUtils.addDays(today, daysAfterToday);
    final use24h = store.settings.use24HourFormat;
    final showShared = store.settings.widgetShowSharedSchedules;

    final days = <String, List<Map<String, dynamic>>>{};

    final totalDays = daysBeforeToday + daysAfterToday;
    for (var i = 0; i <= totalDays; i++) {
      final dateKey = DateKeyUtils.addDays(startKey, i);
      final items = <Map<String, dynamic>>[];

      // User's visible shifts sorted by all-day / start time
      final shifts = store.shiftsForDate(dateKey, onlyVisibleJobs: true).toList();
      shifts.sort((a, b) {
        final tplA = store.templateById(a.templateId);
        final tplB = store.templateById(b.templateId);
        final hasCustomA =
            a.customStartMinutes != null || a.customEndMinutes != null;
        final hasCustomB =
            b.customStartMinutes != null || b.customEndMinutes != null;
        final allDayA = !hasCustomA && (tplA?.isAllDay ?? true);
        final allDayB = !hasCustomB && (tplB?.isAllDay ?? true);
        if (allDayA != allDayB) return allDayA ? -1 : 1;
        final startA = a.customStartMinutes ?? tplA?.startMinutes ?? 0;
        final startB = b.customStartMinutes ?? tplB?.startMinutes ?? 0;
        return startA.compareTo(startB);
      });

      for (final shift in shifts) {
        final tpl = store.templateById(shift.templateId);
        if (tpl == null) continue;
        final hasCustom =
            shift.customStartMinutes != null || shift.customEndMinutes != null;
        final isAllDay = !hasCustom && tpl.isAllDay;
        final startMin = shift.customStartMinutes ?? tpl.startMinutes;
        final endMin = shift.customEndMinutes ?? tpl.endMinutes;
        final label =
            tpl.shortLabel.trim().isNotEmpty ? tpl.shortLabel.trim() : tpl.name;
        final timeStr = isAllDay
            ? ''
            : '${ShiftTemplate.formatMinutesOfDay(startMin, use24h)}-'
                '${ShiftTemplate.formatMinutesOfDay(endMin, use24h)}';

        items.add({
          'label': label,
          'color': tpl.colorValue,
          'time': timeStr,
          'isShared': false,
          'owner': null,
        });
      }

      // Shared schedules (if enabled)
      if (showShared) {
        final sharedList = store.sharedEntriesForDate(dateKey);
        for (final pair in sharedList) {
          final entry = pair.entry;
          final schedule = pair.schedule;
          final label = entry.label.trim().isNotEmpty
              ? entry.label.trim()
              : schedule.ownerName;
          final timeStr = entry.isAllDay
              ? ''
              : '${ShiftTemplate.formatMinutesOfDay(entry.startMinutes, use24h)}-'
                  '${ShiftTemplate.formatMinutesOfDay(entry.endMinutes, use24h)}';
          items.add({
            'label': label,
            'color': entry.colorValue,
            'time': timeStr,
            'isShared': true,
            'owner': schedule.ownerName,
          });
        }
      }

      if (items.isNotEmpty) {
        days[dateKey] = items;
      }
    }

    return {
      'generatedAt': effectiveNow.toUtc().toIso8601String(),
      'todayKey': today,
      'rangeStart': startKey,
      'rangeEnd': endKey,
      'firstDayOfWeek': store.settings.firstDayOfWeek,
      'localeCode': store.settings.localeCode,
      'showSharedSchedules': showShared,
      'backgroundOpacity': store.settings.widgetBackgroundOpacity,
      'days': days,
    };
  }

  static String buildPayloadJson(
    SmenaStore store, {
    DateTime? now,
  }) =>
      jsonEncode(buildPayload(store, now: now));

  static Future<bool> pushToNativeWidgets(SmenaStore store) async {
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      return false;
    }
    try {
      final jsonStr = buildPayloadJson(store);
      final result = await _channel.invokeMethod<dynamic>(
        'updateWidgetData',
        {'json': jsonStr},
      );
      if (result is bool) return result;
      return true;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      debugPrint('WidgetSyncService platform error: ${e.message}');
      return false;
    } catch (e) {
      debugPrint('WidgetSyncService error: $e');
      return false;
    }
  }
}
