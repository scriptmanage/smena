import 'package:flutter_test/flutter_test.dart';
import 'package:smena/data/default_seed.dart';
import 'package:smena/l10n/smena_l10n.dart';
import 'package:smena/models/models.dart';
import 'package:smena/state/smena_store.dart';

void main() {
  group('ShiftTemplate duration & pay math', () {
    test('overnight shift 18:30 - 06:30 equals 12 hours', () {
      const night = ShiftTemplate(
        id: 'night',
        jobId: 'job1',
        name: 'Ночь',
        shortLabel: 'Н',
        colorValue: 0xFF6C8CFF,
        iconKey: 'moon',
        startMinutes: 18 * 60 + 30,
        endMinutes: 6 * 60 + 30,
      );
      expect(night.isOvernight, isTrue);
      expect(night.grossMinutes, 720);
      expect(night.netMinutes, 720);
      expect(night.grossHours, closeTo(12.0, 0.0001));
      expect(night.netHours, closeTo(12.0, 0.0001));
      expect(night.formattedTimeRange(true), '18:30 - 06:30');
      expect(night.formattedTimeRange(false), '6:30 PM - 6:30 AM');
      expect(night.estimatedBasePay(500), closeTo(6000.0, 0.001));
    });

    test('same-day shift with unpaid break deduction', () {
      const day = ShiftTemplate(
        id: 'day',
        jobId: 'job1',
        name: 'День',
        colorValue: 0xFFFF5C72,
        startMinutes: 9 * 60,
        endMinutes: 18 * 60,
        unpaidBreakMinutes: 60,
        hourlyRate: 800,
      );
      expect(day.isOvernight, isFalse);
      expect(day.grossMinutes, 540);
      expect(day.netMinutes, 480);
      expect(day.grossHours, closeTo(9.0, 0.0001));
      expect(day.netHours, closeTo(8.0, 0.0001));
      expect(day.formattedTimeRange(true), '09:00 - 18:00');
      // Uses template hourlyRate (800) over job default (400).
      expect(day.estimatedBasePay(400), closeTo(6400.0, 0.001));
    });

    test('unpaid break larger than gross clamps netMinutes to 0', () {
      const shortShift = ShiftTemplate(
        id: 's',
        jobId: 'job1',
        name: 'Короткая',
        colorValue: 0xFF3E7BFA,
        startMinutes: 10 * 60,
        endMinutes: 10 * 60 + 30,
        unpaidBreakMinutes: 45,
      );
      expect(shortShift.grossMinutes, 30);
      expect(shortShift.netMinutes, 0);
      expect(shortShift.estimatedBasePay(1000), 0.0);
    });

    test('equal start and end time is treated as 24h overnight shift', () {
      const fullDay = ShiftTemplate(
        id: 'sutki',
        jobId: 'job1',
        name: 'Сутки',
        colorValue: 0xFF22C55E,
        startMinutes: 8 * 60,
        endMinutes: 8 * 60,
      );
      expect(fullDay.isOvernight, isTrue);
      expect(fullDay.grossMinutes, 1440);
      expect(fullDay.grossHours, closeTo(24.0, 0.0001));
    });

    test('all-day shift has zero duration and ignores overnight flag', () {
      const vac = ShiftTemplate(
        id: 'vac',
        jobId: 'job1',
        name: 'Отпуск',
        colorValue: 0xFFF5A623,
        isAllDay: true,
        startMinutes: 18 * 60,
        endMinutes: 6 * 60,
        unpaidBreakMinutes: 30,
      );
      expect(vac.isOvernight, isFalse);
      expect(vac.grossMinutes, 0);
      expect(vac.netMinutes, 0);
      expect(vac.formattedTimeRange(true, allDayLabel: 'Весь день'), 'Весь день');
      expect(vac.estimatedBasePay(999), 0.0);
    });

    test('fixed pay shift returns fixedPay even when all-day', () {
      const fixed = ShiftTemplate(
        id: 'fix',
        jobId: 'job1',
        name: 'Дежурство',
        colorValue: 0xFF8B5CF6,
        isAllDay: true,
        payType: PayType.fixed,
        fixedPay: 7500,
      );
      expect(fixed.estimatedBasePay(500), closeTo(7500.0, 0.001));
    });
  });

  group('PeriodStats earnings, overtime, bonuses & per-day overrides', () {
    test('overtime multiplier earnings and bonus per shift', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      final job = store.jobs.first.copyWith(defaultHourlyRate: 1000);
      store.updateJob(job);

      const tpl = ShiftTemplate(
        id: 'tpl_ot',
        jobId: DefaultSeed.defaultJobId,
        name: 'Смена+',
        colorValue: 0xFFFF5C72,
        startMinutes: 8 * 60,
        endMinutes: 16 * 60 + 30, // 8.5h gross
        unpaidBreakMinutes: 30, // 8h net
        overtimeMultiplier: 1.5,
        bonusPerShift: 500,
      );
      store.addTemplate(tpl);

      store.addShiftEntry(
        ShiftEntry(
          id: 'e1',
          dateKey: '2026-12-05',
          templateId: tpl.id,
          jobId: job.id,
          overtimeMinutes: 120, // 2h OT * 1000 * 1.5 = 3000
          extraPay: 250,
          createdAt: DateTime.utc(2026, 12, 5),
        ),
      );

      final stats = store.computePeriodStats(
        startKey: '2026-12-01',
        endKey: '2026-12-31',
      );
      expect(stats.totalShifts, 1);
      expect(stats.totalGrossMinutes, 510);
      expect(stats.totalUnpaidBreakMinutes, 30);
      expect(stats.totalNetMinutes, 480);
      expect(stats.totalOvertimeMinutes, 120);
      expect(stats.totalBaseEarnings, closeTo(8000, 0.001));
      expect(stats.totalOvertimeEarnings, closeTo(3000, 0.001));
      expect(stats.totalBonusEarnings, closeTo(750, 0.001));
      expect(stats.totalEarnings, closeTo(11750, 0.001));
      expect(stats.perDayMinutes['2026-12-05'], 600); // 480 net + 120 OT
    });

    test('fixed pay + bonus + extra pay + overtime', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      final job = store.jobs.first.copyWith(defaultHourlyRate: 400);
      store.updateJob(job);

      const tpl = ShiftTemplate(
        id: 'tpl_fixed',
        jobId: DefaultSeed.defaultJobId,
        name: 'Окладная',
        colorValue: 0xFF3E7BFA,
        startMinutes: 9 * 60,
        endMinutes: 17 * 60,
        payType: PayType.fixed,
        fixedPay: 5000,
        overtimeMultiplier: 2.0,
        bonusPerShift: 300,
      );
      store.addTemplate(tpl);
      store.addShiftEntry(
        ShiftEntry(
          id: 'ef1',
          dateKey: '2026-12-10',
          templateId: tpl.id,
          jobId: job.id,
          overtimeMinutes: 60, // 1h * 400 * 2.0 = 800
          extraPay: 200,
          createdAt: DateTime.utc(2026, 12, 10),
        ),
      );

      final stats = store.computePeriodStats(
        startKey: '2026-12-01',
        endKey: '2026-12-31',
      );
      expect(stats.totalBaseEarnings, closeTo(5000, 0.001));
      expect(stats.totalOvertimeEarnings, closeTo(800, 0.001));
      expect(stats.totalBonusEarnings, closeTo(500, 0.001));
      expect(stats.totalEarnings, closeTo(6300, 0.001));
    });

    test('custom per-day override replaces start, end, and unpaid break', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      final job = store.jobs.first.copyWith(defaultHourlyRate: 600);
      store.updateJob(job);

      // Override Day template (hourly, default 06:30-18:30, 0m break) with 20:00-06:00, 30m break
      store.addShiftEntry(
        ShiftEntry(
          id: 'ovr1',
          dateKey: '2026-12-15',
          templateId: DefaultSeed.dayTemplateId,
          jobId: job.id,
          customStartMinutes: 20 * 60,
          customEndMinutes: 6 * 60, // 10h overnight
          customUnpaidBreakMinutes: 30, // 9.5h net
          createdAt: DateTime.utc(2026, 12, 15),
        ),
      );

      final stats = store.computePeriodStats(
        startKey: '2026-12-01',
        endKey: '2026-12-31',
      );
      expect(stats.totalGrossMinutes, 600);
      expect(stats.totalUnpaidBreakMinutes, 30);
      expect(stats.totalNetMinutes, 570);
      expect(stats.totalNetHours, closeTo(9.5, 0.0001));
      expect(stats.totalBaseEarnings, closeTo(5700, 0.001));
    });
  });

  group('Currency symbols & DST-safe DateKeyUtils', () {
    test('currency symbols match expected glyphs', () {
      expect(currencySymbol('RUB'), '₽');
      expect(currencySymbol('USD'), r'$');
      expect(currencySymbol('EUR'), '€');
      expect(currencySymbol('UAH'), '₴');
      expect(currencySymbol('BYN'), 'Br');
      expect(currencySymbol('KZT'), '₸');
      expect(currencySymbol('GBP'), '£');
      expect(currencySymbol('jpy'), 'jpy');
    });

    test('DateKeyUtils handles DST spring-forward, fall-back, leap years & ISO weeks', () {
      // Spring forward (Europe/US DST)
      expect(DateKeyUtils.addDays('2026-03-07', 2), '2026-03-09');
      expect(DateKeyUtils.daysBetween('2026-03-07', '2026-03-09'), 2);
      expect(DateKeyUtils.addDays('2026-03-28', 2), '2026-03-30');
      expect(DateKeyUtils.daysBetween('2026-03-28', '2026-03-30'), 2);

      // Fall back (Europe/US DST)
      expect(DateKeyUtils.addDays('2026-10-24', 2), '2026-10-26');
      expect(DateKeyUtils.daysBetween('2026-10-24', '2026-10-26'), 2);
      expect(DateKeyUtils.addDays('2026-10-31', 2), '2026-11-02');
      expect(DateKeyUtils.daysBetween('2026-10-31', '2026-11-02'), 2);

      // Year & leap-year boundaries
      expect(DateKeyUtils.addDays('2024-02-28', 1), '2024-02-29');
      expect(DateKeyUtils.addDays('2024-02-29', 1), '2024-03-01');
      expect(DateKeyUtils.addDays('2026-02-28', 1), '2026-03-01');
      expect(DateKeyUtils.addDays('2026-12-31', 1), '2027-01-01');
      expect(DateKeyUtils.addDays('2027-01-01', -1), '2026-12-31');

      // Month clamping
      expect(DateKeyUtils.addMonths('2026-01-31', 1), '2026-02-28');
      expect(DateKeyUtils.addMonths('2024-01-31', 1), '2024-02-29');
      expect(DateKeyUtils.addMonths('2026-12-15', 2), '2027-02-15');
      expect(DateKeyUtils.addMonths('2026-01-15', -2), '2025-11-15');

      // Week boundaries (Mon=1 vs Sun=7)
      expect(DateKeyUtils.weekStartKey('2026-12-25', DateTime.monday), '2026-12-21');
      expect(DateKeyUtils.weekEndKey('2026-12-25', DateTime.monday), '2026-12-27');
      expect(DateKeyUtils.weekStartKey('2026-12-25', DateTime.sunday), '2026-12-20');
      expect(DateKeyUtils.weekEndKey('2026-12-25', DateTime.sunday), '2026-12-26');

      // ISO week numbers
      expect(DateKeyUtils.isoWeekNumber('2026-01-01'), 1);
      expect(DateKeyUtils.isoWeekNumber('2026-12-28'), 53);

      // Validation
      expect(DateKeyUtils.isValidDateKey('2024-02-29'), isTrue);
      expect(DateKeyUtils.isValidDateKey('2026-02-29'), isFalse);
      expect(DateKeyUtils.isValidDateKey('2026-13-01'), isFalse);
      expect(DateKeyUtils.isValidDateKey('bad-key'), isFalse);
    });
  });
}
