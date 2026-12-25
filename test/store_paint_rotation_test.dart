import 'package:flutter_test/flutter_test.dart';
import 'package:smena/data/default_seed.dart';
import 'package:smena/models/models.dart';
import 'package:smena/state/smena_store.dart';

void main() {
  group('Paint Mode tap, drag stroke, undo/redo, replace/add & eraser', () {
    test('single tap paints one shift and records one undo step', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      store.enterPaintMode(
        brush: const PaintBrush.template(DefaultSeed.dayTemplateId),
      );
      expect(store.isPaintMode, isTrue);

      store.paintDate('2026-12-01');
      expect(store.shiftsForDate('2026-12-01').length, 1);
      expect(store.shiftsForDate('2026-12-01').first.templateId, DefaultSeed.dayTemplateId);
      expect(store.undoCount, 1);

      store.undo();
      expect(store.shiftsForDate('2026-12-01'), isEmpty);
      expect(store.canRedo, isTrue);

      store.redo();
      expect(store.shiftsForDate('2026-12-01').length, 1);

      store.exitPaintMode();
      expect(store.isPaintMode, isFalse);
    });

    test('drag stroke across multiple dates creates exactly one undo entry', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      store.enterPaintMode(
        brush: const PaintBrush.template(DefaultSeed.nightTemplateId),
      );

      store.beginPaintStroke();
      store.paintDate('2026-12-01');
      store.paintDate('2026-12-02');
      store.paintDate('2026-12-03');
      store.paintDate('2026-12-04');
      store.paintDate('2026-12-04'); // duplicate during same drag
      store.endPaintStroke();

      expect(store.shiftsInRange('2026-12-01', '2026-12-04').length, 4);
      expect(store.undoCount, 1);

      store.undo();
      expect(store.shiftsInRange('2026-12-01', '2026-12-04'), isEmpty);
      expect(store.redoCount, 1);

      store.redo();
      expect(store.shiftsInRange('2026-12-01', '2026-12-04').length, 4);
    });

    test('replace mode swaps shift; add mode stacks distinct templates', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      store.enterPaintMode(
        brush: const PaintBrush.template(DefaultSeed.dayTemplateId),
      );
      store.setPaintReplaceMode(true);
      store.paintDate('2026-12-10');
      expect(store.shiftsForDate('2026-12-10').length, 1);

      // Replace mode overwrites Day with Night.
      store.setPaintBrush(const PaintBrush.template(DefaultSeed.nightTemplateId));
      store.paintDate('2026-12-10');
      expect(store.shiftsForDate('2026-12-10').length, 1);
      expect(store.shiftsForDate('2026-12-10').first.templateId, DefaultSeed.nightTemplateId);

      // Add mode stacks Day alongside Night, but prevents exact duplicate.
      store.setPaintReplaceMode(false);
      store.setPaintBrush(const PaintBrush.template(DefaultSeed.dayTemplateId));
      store.paintDate('2026-12-10');
      store.paintDate('2026-12-10'); // duplicate ignored
      final entries = store.shiftsForDate('2026-12-10');
      expect(entries.length, 2);
      expect(
        entries.map((e) => e.templateId).toSet(),
        {DefaultSeed.dayTemplateId, DefaultSeed.nightTemplateId},
      );
    });

    test('eraser brush clears shifts on tapped and dragged dates', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      store.enterPaintMode(
        brush: const PaintBrush.template(DefaultSeed.dayTemplateId),
      );
      store.beginPaintStroke();
      store.paintDate('2026-12-01');
      store.paintDate('2026-12-02');
      store.paintDate('2026-12-03');
      store.endPaintStroke();

      store.setPaintBrush(const PaintBrush.eraser());
      store.beginPaintStroke();
      store.paintDate('2026-12-01');
      store.paintDate('2026-12-03');
      store.paintDate('2026-12-04'); // empty day - ignored
      store.endPaintStroke();

      expect(store.shiftsForDate('2026-12-01'), isEmpty);
      expect(store.shiftsForDate('2026-12-02').length, 1);
      expect(store.shiftsForDate('2026-12-03'), isEmpty);
      expect(store.undoCount, 2);

      // Undo restores erased shifts in one step.
      store.undo();
      expect(store.shiftsInRange('2026-12-01', '2026-12-03').length, 3);
    });
  });

  group('Rotation application across month & year boundaries', () {
    test('2/2 rotation crosses December -> January cleanly', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      final rot = store.rotations.firstWhere((r) => r.id == 'rot_2_2');
      final added = store.applyRotation(rot, '2026-12-30', '2027-01-06');
      // Cycle: [Day, Day, null, null] across 8 days => 4 shifts
      expect(added, 4);
      expect(store.shiftsForDate('2026-12-30').single.templateId, DefaultSeed.dayTemplateId);
      expect(store.shiftsForDate('2026-12-31').single.templateId, DefaultSeed.dayTemplateId);
      expect(store.shiftsForDate('2027-01-01'), isEmpty);
      expect(store.shiftsForDate('2027-01-02'), isEmpty);
      expect(store.shiftsForDate('2027-01-03').single.templateId, DefaultSeed.dayTemplateId);
      expect(store.shiftsForDate('2027-01-04').single.templateId, DefaultSeed.dayTemplateId);
      expect(store.shiftsForDate('2027-01-05'), isEmpty);
      expect(store.shiftsForDate('2027-01-06'), isEmpty);
    });

    test('День/Ночь/Отсыпной/Выходной rotation applies exact 4-day cycle', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      final rot = store.rotations.firstWhere((r) => r.id == 'rot_dnrw');
      expect(rot.cycleLength, 4);
      final added = store.applyRotation(rot, '2026-11-29', '2026-12-06');
      expect(added, 4);
      expect(store.shiftsForDate('2026-11-29').single.templateId, DefaultSeed.dayTemplateId);
      expect(store.shiftsForDate('2026-11-30').single.templateId, DefaultSeed.nightTemplateId);
      expect(store.shiftsForDate('2026-12-01'), isEmpty);
      expect(store.shiftsForDate('2026-12-02'), isEmpty);
      expect(store.shiftsForDate('2026-12-03').single.templateId, DefaultSeed.dayTemplateId);
      expect(store.shiftsForDate('2026-12-04').single.templateId, DefaultSeed.nightTemplateId);
      expect(store.shiftsForDate('2026-12-05'), isEmpty);
      expect(store.shiftsForDate('2026-12-06'), isEmpty);
    });

    test('DuPont 28-day rotation applies across month boundary with expected count', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      final rot = store.rotations.firstWhere((r) => r.id == 'rot_dupont');
      expect(rot.cycleLength, 28);
      final expectedWorkDays = rot.steps.where((s) => s != null).length;

      final added = store.applyRotation(rot, '2026-12-20', '2027-01-16');
      expect(added, expectedWorkDays);
      expect(store.shiftsInRange('2026-12-20', '2027-01-16').length, expectedWorkDays);
    });
  });

  group('Recurring events expansion & search', () {
    test('expands daily, weekly, monthly, and yearly recurrences', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      store.addEvent(
        const CalendarEvent(
          id: 'evt_d',
          calendarId: DefaultSeed.defaultCalendarId,
          title: 'Зарядка',
          dateKey: '2026-01-01',
          recurrence: EventRecurrence.daily,
          recurrenceEndKey: '2026-01-03',
        ),
      );
      store.addEvent(
        const CalendarEvent(
          id: 'evt_w',
          calendarId: DefaultSeed.defaultCalendarId,
          title: 'Планерка',
          dateKey: '2026-01-05', // Monday
          recurrence: EventRecurrence.weekly,
          recurrenceEndKey: '2026-01-20',
        ),
      );
      store.addEvent(
        const CalendarEvent(
          id: 'evt_y',
          calendarId: DefaultSeed.defaultCalendarId,
          title: 'Високосный день',
          dateKey: '2024-02-29',
          recurrence: EventRecurrence.yearly,
        ),
      );

      expect(store.eventsForDate('2026-01-02').map((e) => e.id), contains('evt_d'));
      expect(store.eventsForDate('2026-01-04').map((e) => e.id), isNot(contains('evt_d')));
      expect(store.eventsForDate('2026-01-12').map((e) => e.id), contains('evt_w'));
      expect(store.eventsForDate('2026-01-19').map((e) => e.id), contains('evt_w'));
      expect(store.eventsForDate('2026-01-26').map((e) => e.id), isNot(contains('evt_w')));
      // Leap-day yearly event clamps to Feb 28 on non-leap years.
      expect(store.eventsForDate('2025-02-28').map((e) => e.id), contains('evt_y'));
      expect(store.eventsForDate('2028-02-29').map((e) => e.id), contains('evt_y'));
    });

    test('search finds shifts by template name, notes, location and events', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      store.addShiftEntry(
        ShiftEntry(
          id: 's_search',
          dateKey: '2026-12-14',
          templateId: DefaultSeed.nightTemplateId,
          jobId: DefaultSeed.defaultJobId,
          notes: 'Смена в кардиологии',
          location: 'Корпус Б',
          createdAt: DateTime.utc(2026, 12, 14),
        ),
      );
      store.addEvent(
        const CalendarEvent(
          id: 'e_search',
          calendarId: DefaultSeed.defaultCalendarId,
          title: 'Стоматолог',
          dateKey: '2026-12-16',
          location: 'Клиника Улыбка',
        ),
      );

      expect(store.search('кардиол').length, 1);
      expect(store.search('корпус б').first.dateKey, '2026-12-14');
      expect(store.search('ночь').length, 1);
      expect(store.search('стоматолог').first.dateKey, '2026-12-16');
      expect(store.search('улыбка').first.isShift, isFalse);
      expect(store.search('   '), isEmpty);
    });
  });
}
