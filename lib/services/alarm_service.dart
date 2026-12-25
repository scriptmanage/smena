import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../l10n/smena_l10n.dart';
import '../models/models.dart';
import '../state/smena_store.dart';

class AlarmService {
  AlarmService._();

  static final AlarmService instance = AlarmService._();

  static const String _channelId = 'smena_shift_alarms';
  static const String _channelName = 'Shift Alarms';
  static const String _channelDescription = 'Upcoming shift start reminders';
  static const int _maxScheduledAlarms = 60;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  bool get _isSupportedMobile =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  Future<void> init() async {
    if (!_isSupportedMobile || _initialized) return;

    tzdata.initializeTimeZones();

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    await _plugin.initialize(settings);
    _initialized = true;
  }

  Future<bool> requestPermissions() async {
    if (!_isSupportedMobile) return false;
    await init();

    if (Platform.isAndroid) {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final notifGranted =
          await androidPlugin?.requestNotificationsPermission() ?? false;
      try {
        await androidPlugin?.requestExactAlarmsPermission();
      } catch (e) {
        debugPrint('AlarmService exact alarm permission request error: $e');
      }
      return notifGranted;
    }

    if (Platform.isIOS) {
      final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      final granted = await iosPlugin?.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }

    return false;
  }

  Future<void> syncAlarms(SmenaStore store) async {
    if (!_isSupportedMobile) return;
    await init();
    await cancelAll();

    if (!store.settings.alarmsEnabled) return;

    final l10n = store.l10n;
    final now = DateTime.now();
    final todayKey = DateKeyUtils.todayKey();
    final endKey = DateKeyUtils.addDays(todayKey, 30);
    final entries = store.shiftsInRange(
      todayKey,
      endKey,
      onlyVisibleJobs: true,
    );

    final notificationDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
        presentBadge: false,
      ),
    );

    var scheduled = 0;
    for (final entry in entries) {
      if (scheduled >= _maxScheduledAlarms) break;
      final tpl = store.templateById(entry.templateId);
      if (tpl == null) continue;

      final hasCustom =
          entry.customStartMinutes != null || entry.customEndMinutes != null;
      final isAllDay = !hasCustom && tpl.isAllDay;
      if (isAllDay) continue;

      final startMinutes =
          (entry.customStartMinutes ?? tpl.startMinutes).clamp(0, 1439);
      final offsetMinutes =
          tpl.alarmOffsetMinutes ?? store.settings.defaultAlarmMinutes;
      final date = DateKeyUtils.parseDateKey(entry.dateKey);
      final shiftStart = DateTime(
        date.year,
        date.month,
        date.day,
        startMinutes ~/ 60,
        startMinutes % 60,
      );
      final alarmTime = shiftStart.subtract(Duration(minutes: offsetMinutes));
      if (!alarmTime.isAfter(now)) continue;

      final tzDate = tz.TZDateTime.from(alarmTime, tz.local);
      final timeStr = ShiftTemplate.formatMinutesOfDay(
        startMinutes,
        store.settings.use24HourFormat,
      );
      final job = store.jobById(entry.jobId);
      final title = tpl.name;
      final body = [
        timeStr,
        if (job != null && job.name.isNotEmpty) job.name,
        if (entry.location.isNotEmpty)
          entry.location
        else if (tpl.location.isNotEmpty)
          tpl.location,
      ].join(' • ');

      final notifId = _stableNotificationId(entry.id, scheduled);
      try {
        await _plugin.zonedSchedule(
          notifId,
          title,
          body.isEmpty ? l10n.alarm : body,
          tzDate,
          notificationDetails,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          payload: entry.dateKey,
        );
      } catch (_) {
        try {
          await _plugin.zonedSchedule(
            notifId,
            title,
            body.isEmpty ? l10n.alarm : body,
            tzDate,
            notificationDetails,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
            payload: entry.dateKey,
          );
        } catch (e) {
          debugPrint('AlarmService schedule error for ${entry.id}: $e');
          continue;
        }
      }
      scheduled++;
    }
  }

  Future<void> cancelAll() async {
    if (!_isSupportedMobile) return;
    if (!_initialized) return;
    try {
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('AlarmService cancelAll error: $e');
    }
  }

  int _stableNotificationId(String entryId, int fallbackIndex) {
    var hash = 2166136261;
    for (final code in entryId.codeUnits) {
      hash ^= code;
      hash = (hash * 16777619) & 0x7FFFFFFF;
    }
    return (hash + fallbackIndex) & 0x7FFFFFFF;
  }
}
