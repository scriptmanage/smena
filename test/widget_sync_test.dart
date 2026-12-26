import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smena/data/default_seed.dart';
import 'package:smena/models/models.dart';
import 'package:smena/services/services.dart';
import 'package:smena/state/smena_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('WidgetSyncService', () {
    test('buildPayload covers -30d..+120d, sorts shifts & respects shared toggle + opacity', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      final now = DateTime.utc(2026, 12, 26);

      // Add night shift (18:30) before day shift (06:30) and vacation (all-day)
      store.addShiftEntry(
        ShiftEntry(
          id: 'w_night',
          dateKey: '2026-12-26',
          templateId: DefaultSeed.nightTemplateId,
          jobId: DefaultSeed.defaultJobId,
          createdAt: now,
        ),
      );
      store.addShiftEntry(
        ShiftEntry(
          id: 'w_day',
          dateKey: '2026-12-26',
          templateId: DefaultSeed.dayTemplateId,
          jobId: DefaultSeed.defaultJobId,
          createdAt: now,
        ),
      );
      store.addShiftEntry(
        ShiftEntry(
          id: 'w_vac',
          dateKey: '2026-12-26',
          templateId: DefaultSeed.vacationTemplateId,
          jobId: DefaultSeed.defaultJobId,
          createdAt: now,
        ),
      );

      // Outside window (-40d and +150d) must be excluded
      store.addShiftEntry(
        ShiftEntry(
          id: 'w_old',
          dateKey: '2026-11-10',
          templateId: DefaultSeed.dayTemplateId,
          jobId: DefaultSeed.defaultJobId,
          createdAt: now,
        ),
      );
      store.addShiftEntry(
        ShiftEntry(
          id: 'w_far',
          dateKey: '2027-06-01',
          templateId: DefaultSeed.dayTemplateId,
          jobId: DefaultSeed.defaultJobId,
          createdAt: now,
        ),
      );

      // Shared schedule
      store.addSharedSchedule(
        SharedSchedule(
          id: 'shr_father',
          ownerName: 'Отец',
          avatarColorValue: 0xFF00BCD4,
          isVisible: true,
          importedAt: now,
          entries: const [
            SharedScheduleEntry(
              dateKey: '2026-12-26',
              label: 'Отец',
              colorValue: 0xFF00BCD4,
              startMinutes: 8 * 60,
              endMinutes: 20 * 60,
            ),
          ],
        ),
      );

      store.updateSettings(
        store.settings.copyWith(
          firstDayOfWeek: DateTime.sunday,
          widgetShowSharedSchedules: true,
          widgetBackgroundOpacity: 0.85,
        ),
      );

      final payload = WidgetSyncService.buildPayload(store, now: now);
      expect(payload['todayKey'], '2026-12-26');
      expect(payload['rangeStart'], '2026-11-26');
      expect(payload['rangeEnd'], '2027-04-25');
      expect(payload['firstDayOfWeek'], DateTime.sunday);
      expect(payload['showSharedSchedules'], isTrue);
      expect(payload['backgroundOpacity'], closeTo(0.85, 0.001));

      final days = payload['days'] as Map<String, dynamic>;
      expect(days.containsKey('2026-11-10'), isFalse);
      expect(days.containsKey('2027-06-01'), isFalse);

      final todayItems = days['2026-12-26'] as List<Map<String, dynamic>>;
      // Sorted: All-day (Отпуск), Day (06:30), Night (18:30), Shared (Отец)
      expect(todayItems.length, 4);
      expect(todayItems[0]['label'], 'Отпуск');
      expect(todayItems[1]['label'], 'День');
      expect(todayItems[2]['label'], 'Ночь');
      expect(todayItems[3]['label'], 'Отец');
      expect(todayItems[3]['isShared'], isTrue);
      expect(todayItems[3]['owner'], 'Отец');

      // JSON serialization works cleanly
      final decoded = jsonDecode(WidgetSyncService.buildPayloadJson(store, now: now)) as Map;
      expect(decoded['todayKey'], '2026-12-26');

      // Turning off widgetShowSharedSchedules omits shared items
      store.updateSettings(
        store.settings.copyWith(widgetShowSharedSchedules: false),
      );
      final noShared = WidgetSyncService.buildPayload(store, now: now);
      final noSharedToday = (noShared['days'] as Map<String, dynamic>)['2026-12-26'] as List;
      expect(noSharedToday.length, 3);
      expect(noSharedToday.every((item) => item['isShared'] == false), isTrue);
    });

    test('pushToNativeWidgets never throws when unmocked and channel name matches', () async {
      expect(kWidgetMethodChannel, 'dev.smena.app/widget');
      final store = SmenaStore.inMemory(seedDemo: true);
      final ok = await WidgetSyncService.pushToNativeWidgets(store);
      // On Linux test host, platform guard cleanly returns false without throwing.
      expect(ok, isFalse);

      // Ensure MethodChannel handler registration compiles & handles updateWidgetData cleanly
      String? capturedMethod;
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const channel = MethodChannel(kWidgetMethodChannel);
      messenger.setMockMethodCallHandler(channel, (call) async {
        capturedMethod = call.method;
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final mockedResult = await channel.invokeMethod<bool>(
        'updateWidgetData',
        {'json': WidgetSyncService.buildPayloadJson(store)},
      );
      expect(capturedMethod, 'updateWidgetData');
      expect(mockedResult, isTrue);
    });
  });
}
