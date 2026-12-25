import 'package:flutter_test/flutter_test.dart';
import 'package:smena/data/default_seed.dart';
import 'package:smena/l10n/smena_l10n.dart';
import 'package:smena/models/models.dart';
import 'package:smena/state/smena_store.dart';

void main() {
  group('DateKeyUtils', () {
    test('handles DST boundaries and leap years cleanly', () {
      expect(DateKeyUtils.addDays('2026-03-28', 2), '2026-03-30');
      expect(DateKeyUtils.daysBetween('2026-03-28', '2026-03-30'), 2);
      expect(DateKeyUtils.addDays('2024-02-28', 1), '2024-02-29');
      expect(DateKeyUtils.addDays('2026-02-28', 1), '2026-03-01');
      expect(DateKeyUtils.addMonths('2026-01-31', 1), '2026-02-28');
      expect(DateKeyUtils.isValidDateKey('2026-02-29'), isFalse);
      expect(DateKeyUtils.isValidDateKey('2024-02-29'), isTrue);
    });
  });

  group('ShiftTemplate calculations', () {
    test('day, night overnight, and all-day durations', () {
      final day = ShiftTemplate(
        id: 'd',
        jobId: 'j',
        name: 'День',
        colorValue: 0xFFFF5C72,
        startMinutes: 6 * 60 + 30,
        endMinutes: 18 * 60 + 30,
        unpaidBreakMinutes: 30,
      );
      expect(day.isOvernight, isFalse);
      expect(day.grossMinutes, 720);
      expect(day.netMinutes, 690);
      expect(day.formattedTimeRange(true), '06:30 - 18:30');
      expect(day.estimatedBasePay(1000), closeTo(11500, 0.001));

      final night = ShiftTemplate(
        id: 'n',
        jobId: 'j',
        name: 'Ночь',
        colorValue: 0xFF6C8CFF,
        startMinutes: 18 * 60 + 30,
        endMinutes: 6 * 60 + 30,
      );
      expect(night.isOvernight, isTrue);
      expect(night.grossMinutes, 720);
      expect(night.formattedTimeRange(true), '18:30 - 06:30');
    });
  });

  group('SmenaStore', () {
    test('paint stroke records a single undo entry and redo restores it', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      store.enterPaintMode(
        brush: const PaintBrush.template(DefaultSeed.dayTemplateId),
      );
      store.beginPaintStroke();
      store.paintDate('2026-12-01');
      store.paintDate('2026-12-02');
      store.paintDate('2026-12-03');
      store.endPaintStroke();

      expect(store.shiftsInRange('2026-12-01', '2026-12-03').length, 3);
      expect(store.undoCount, 1);

      store.undo();
      expect(store.shiftsInRange('2026-12-01', '2026-12-03'), isEmpty);

      store.redo();
      expect(store.shiftsInRange('2026-12-01', '2026-12-03').length, 3);
    });

    test('applyRotation and computePeriodStats', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      final job = store.jobs.first.copyWith(defaultHourlyRate: 500);
      store.updateJob(job);

      final rot = store.rotations.firstWhere((r) => r.id == 'rot_2_2');
      final added = store.applyRotation(rot, '2026-12-01', '2026-12-08');
      expect(added, 4);

      final stats = store.computePeriodStats(
        startKey: '2026-12-01',
        endKey: '2026-12-08',
      );
      expect(stats.totalShifts, 4);
      expect(stats.totalNetHours, closeTo(48, 0.001));
      expect(stats.totalBaseEarnings, closeTo(24000, 0.001));
      expect(stats.totalEarnings, closeTo(24000, 0.001));
    });

    test('eventsForDate expands recurring events and respects endKey', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      store.addEvent(
        const CalendarEvent(
          id: 'evt_m',
          calendarId: DefaultSeed.defaultCalendarId,
          title: 'Зарплата',
          dateKey: '2026-01-31',
          recurrence: EventRecurrence.monthly,
          recurrenceEndKey: '2026-03-31',
        ),
      );
      expect(store.eventsForDate('2026-02-28').length, 1);
      expect(store.eventsForDate('2026-03-31').length, 1);
      expect(store.eventsForDate('2026-04-30'), isEmpty);
    });

    test('JSON round-trip preserves state', () {
      final store = SmenaStore.inMemory(seedDemo: true);
      final json = store.toJson();
      final restored = SmenaStore.inMemory(seedDemo: false);
      restored.loadFromJson(json, persist: false, clearUndo: true);
      expect(restored.jobs.length, store.jobs.length);
      expect(restored.templates.length, store.templates.length);
      expect(restored.shiftEntries.length, store.shiftEntries.length);
      expect(restored.rotations.length, store.rotations.length);
    });
  });
}
