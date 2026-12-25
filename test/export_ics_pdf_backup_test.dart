import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:smena/data/default_seed.dart';
import 'package:smena/data/holidays.dart';
import 'package:smena/models/models.dart';
import 'package:smena/services/services.dart';
import 'package:smena/state/smena_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('IcsService roundtrip', () {
    test('exports and parses overnight shift, all-day shift, recurring event & Cyrillic', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      store.addShiftEntry(
        ShiftEntry(
          id: 'sh_night',
          dateKey: '2026-12-31',
          templateId: DefaultSeed.nightTemplateId, // 18:30 - 06:30 overnight
          jobId: DefaultSeed.defaultJobId,
          notes: 'Новогоднее дежурство',
          location: 'Станция №1',
          createdAt: DateTime.utc(2026, 12, 31),
        ),
      );
      store.addShiftEntry(
        ShiftEntry(
          id: 'sh_vac',
          dateKey: '2027-01-05',
          templateId: DefaultSeed.vacationTemplateId, // all-day
          jobId: DefaultSeed.defaultJobId,
          createdAt: DateTime.utc(2027, 1, 5),
        ),
      );
      store.addEvent(
        const CalendarEvent(
          id: 'evt_rec',
          calendarId: DefaultSeed.defaultCalendarId,
          title: 'Аванс и премия',
          dateKey: '2026-12-15',
          isAllDay: true,
          recurrence: EventRecurrence.monthly,
          recurrenceEndKey: '2027-03-15',
          notes: 'Бухгалтерия',
        ),
      );

      final ics = IcsService.exportToIcs(store);
      expect(ics, contains('BEGIN:VCALENDAR'));
      expect(ics, contains('END:VCALENDAR'));
      // Overnight shift crosses year boundary: 2026-12-31 18:30 -> 2027-01-01 06:30
      expect(ics, contains('DTSTART:20261231T183000'));
      expect(ics, contains('DTEND:20270101T063000'));
      // All-day shift has exclusive next-day DTEND
      expect(ics, contains('DTSTART;VALUE=DATE:20270105'));
      expect(ics, contains('DTEND;VALUE=DATE:20270106'));
      // Recurring rule
      expect(ics, contains('RRULE:FREQ=MONTHLY;UNTIL=20270315'));

      final parsed = IcsService.parseIcsEvents(ics);
      expect(parsed.length, 3);

      final night = parsed.firstWhere((e) => e.title == 'Ночь');
      expect(night.dateKey, '2026-12-31');
      expect(night.isAllDay, isFalse);
      expect(night.startMinutes, 18 * 60 + 30);
      expect(night.endMinutes, 6 * 60 + 30);
      expect(night.location, 'Станция №1');
      expect(night.notes, contains('Новогоднее дежурство'));

      final vac = parsed.firstWhere((e) => e.title == 'Отпуск');
      expect(vac.dateKey, '2027-01-05');
      expect(vac.isAllDay, isTrue);

      final rec = parsed.firstWhere((e) => e.title == 'Аванс и премия');
      expect(rec.recurrence, EventRecurrence.monthly);
      expect(rec.recurrenceEndKey, '2027-03-15');

      // Shared entries expansion keeps recurring event occurrences.
      final shared = IcsService.parseIcsToSharedEntries(ics);
      expect(shared.length, greaterThanOrEqualTo(6));
    });
  });

  group('BackupService JSON & SMENA1 invite codec', () {
    test('full backup roundtrip works for wrapped {data: ...} and raw JSON', () async {
      final original = SmenaStore.inMemory(seedDemo: true);
      original.addEvent(
        const CalendarEvent(
          id: 'evt_bkp',
          calendarId: DefaultSeed.defaultCalendarId,
          title: 'Медосмотр',
          dateKey: '2026-12-22',
        ),
      );

      // Wrapped format
      final wrapped = BackupService.exportFullBackupJson(original);
      final restoredWrapped = SmenaStore.inMemory(seedDemo: false);
      final okWrapped = await BackupService.importFullBackupFromJson(
        restoredWrapped,
        wrapped,
      );
      expect(okWrapped, isTrue);
      expect(restoredWrapped.jobs.length, original.jobs.length);
      expect(restoredWrapped.templates.length, original.templates.length);
      expect(restoredWrapped.shiftEntries.length, original.shiftEntries.length);
      expect(restoredWrapped.events.any((e) => e.title == 'Медосмотр'), isTrue);

      // Raw store JSON format
      final raw = jsonEncode(original.toJson());
      final restoredRaw = SmenaStore.inMemory(seedDemo: false);
      final okRaw = await BackupService.importFullBackupFromJson(
        restoredRaw,
        raw,
      );
      expect(okRaw, isTrue);
      expect(restoredRaw.shiftEntries.length, original.shiftEntries.length);

      // Invalid payload rejected safely
      final bad = await BackupService.importFullBackupFromJson(
        restoredRaw,
        '{"hello":"world"}',
      );
      expect(bad, isFalse);
    });

    test('SMENA1 invite code roundtrips Cyrillic owner name & shift labels', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      store.addShiftEntry(
        ShiftEntry(
          id: 's1',
          dateKey: '2026-12-10',
          templateId: DefaultSeed.dayTemplateId,
          jobId: DefaultSeed.defaultJobId,
          createdAt: DateTime.utc(2026, 12, 10),
        ),
      );
      store.addShiftEntry(
        ShiftEntry(
          id: 's2',
          dateKey: '2026-12-11',
          templateId: DefaultSeed.nightTemplateId,
          jobId: DefaultSeed.defaultJobId,
          createdAt: DateTime.utc(2026, 12, 11),
        ),
      );
      store.addShiftEntry(
        ShiftEntry(
          id: 's3',
          dateKey: '2026-12-12',
          templateId: DefaultSeed.vacationTemplateId,
          jobId: DefaultSeed.defaultJobId,
          createdAt: DateTime.utc(2026, 12, 12),
        ),
      );

      final code = BackupService.createInviteCode(
        store,
        ownerName: 'Алексей Петров',
        avatarColorValue: 0xFF2F7CF6,
        startKey: '2026-12-01',
        endKey: '2026-12-31',
      );
      expect(code.startsWith('SMENA1:'), isTrue);

      final parsed = BackupService.parseInviteCodeOrJson(code);
      expect(parsed.ownerName, 'Алексей Петров');
      expect(parsed.avatarColorValue, 0xFF2F7CF6);
      expect(parsed.entries.length, 3);
      expect(parsed.entries[0].label, store.templateById(DefaultSeed.dayTemplateId)!.shortLabel);
      expect(parsed.entries[1].startMinutes, 18 * 60 + 30);
      expect(parsed.entries[2].isAllDay, isTrue);
    });
  });

  group('PdfExporter Cyrillic PDF generation', () {
    void expectValidPdf(Uint8List bytes) {
      expect(bytes.length, greaterThan(1000));
      final header = ascii.decode(bytes.sublist(0, 5));
      expect(header, '%PDF-');
    }

    test('buildMonthPdf generates valid PDF with Cyrillic content', () async {
      final store = SmenaStore.inMemory(seedDemo: true);
      final bytes = await PdfExporter.buildMonthPdf(store, 2026, 12);
      expectValidPdf(bytes);
    });

    test('buildYearPdf generates valid PDF with Cyrillic content', () async {
      final store = SmenaStore.inMemory(seedDemo: true);
      final bytes = await PdfExporter.buildYearPdf(store, 2026);
      expectValidPdf(bytes);
    });

    test('buildReportPdf generates valid PDF with Cyrillic content', () async {
      final store = SmenaStore.inMemory(seedDemo: true);
      final stats = store.computePeriodStats(
        startKey: '2026-12-01',
        endKey: '2026-12-31',
      );
      final bytes = await PdfExporter.buildReportPdf(
        store,
        stats,
        'Отчет за декабрь 2026',
        subtitle: 'Все работы • ₽',
      );
      expectValidPdf(bytes);
    });
  });

  group('HolidaysData sanity checks (2025-2028)', () {
    test('all 6 supported countries produce valid non-empty holidays across 2025-2028', () {
      expect(
        HolidaysData.supportedCountries,
        containsAll(['RU', 'UA', 'BY', 'KZ', 'US', 'DE']),
      );
      for (final country in HolidaysData.supportedCountries) {
        expect(HolidaysData.countryLabel(country, 'ru'), isNotEmpty);
        expect(HolidaysData.countryLabel(country, 'en'), isNotEmpty);

        for (final year in [2025, 2026, 2027, 2028]) {
          final allForYear = <HolidayItem>[];
          for (var month = 1; month <= 12; month++) {
            final map = HolidaysData.forMonth(year, month, [country], 'ru');
            for (final items in map.values) {
              allForYear.addAll(items);
            }
          }
          expect(
            allForYear,
            isNotEmpty,
            reason: 'Expected holidays for $country in $year',
          );
          for (final item in allForYear) {
            expect(item.name, isNotEmpty);
            expect(item.countryCode, country);
            expect(item.dateKey.startsWith('$year-'), isTrue);
          }
        }
      }

      // Spot-check New Year & known fixed holidays
      expect(
        HolidaysData.forDate('2026-01-01', ['RU'], 'ru'),
        isNotEmpty,
      );
      expect(
        HolidaysData.forDate('2026-07-04', ['US'], 'en'),
        isNotEmpty,
      );
      expect(
        HolidaysData.forDate('2026-10-03', ['DE'], 'en'),
        isNotEmpty,
      );
    });
  });
}
