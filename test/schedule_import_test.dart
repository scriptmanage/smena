import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:smena/data/default_seed.dart';
import 'package:smena/models/models.dart';
import 'package:smena/services/services.dart';
import 'package:smena/state/smena_store.dart';

void main() {
  group('Templates directory real files', () {
    test('example_1year_2x2.json parses & applies cleanly with overrides', () {
      final raw = File('templates/example_1year_2x2.json').readAsStringSync();
      final store = SmenaStore.inMemory(seedDemo: false);
      final preview = ScheduleImportService.previewImport(
        raw,
        store,
        fileName: 'example_1year_2x2.json',
      );

      expect(preview.format, ScheduleImportFormat.smenaScheduleJson);
      expect(preview.hasContent, isTrue);
      expect(preview.startKey, '2027-01-01');
      expect(preview.endKey, '2027-12-31');
      expect(preview.clearDateKeys, containsAll(['2027-01-01', '2027-01-02', '2027-12-31']));

      final result = store.applyBulkScheduleImport(
        preview,
        mode: ImportConflictMode.replaceRange,
      );
      expect(result.importedShifts, greaterThan(150));
      // Explicit null overrides clear rule shifts
      expect(store.shiftsForDate('2027-01-01'), isEmpty);
      expect(store.shiftsForDate('2027-01-02'), isEmpty);
      expect(store.shiftsForDate('2027-02-23'), isEmpty);
      // Rich override on March 8 applies extraPay & notes
      final mar8 = store.shiftsForDate('2027-03-08');
      expect(mar8.length, 1);
      expect(mar8.single.extraPay, closeTo(2500.0, 0.001));
      expect(mar8.single.notes, contains('Праздничная'));
      // Custom times override on May 9
      final may9 = store.shiftsForDate('2027-05-09').single;
      expect(may9.customStartMinutes, 9 * 60);
      expect(may9.customEndMinutes, 18 * 60);
      expect(may9.extraPay, closeTo(3000.0, 0.001));
      // Vacation days
      expect(store.shiftsForDate('2027-07-05').single.templateId, DefaultSeed.vacationTemplateId);
    });

    test('example_3years_pattern.json spans 2027-2029 and imports Отец shared schedule', () {
      final raw = File('templates/example_3years_pattern.json').readAsStringSync();
      final store = SmenaStore.inMemory(seedDemo: false);
      final preview = ScheduleImportService.previewImport(
        raw,
        store,
        fileName: 'example_3years_pattern.json',
      );

      expect(preview.format, ScheduleImportFormat.smenaScheduleJson);
      expect(preview.startKey, '2027-01-01');
      expect(preview.endKey, '2029-12-31');
      expect(preview.sharedSchedules.length, 1);
      expect(preview.sharedSchedules.first.ownerName, 'Отец');
      expect(preview.sharedEntryCount, greaterThan(500));

      final result = store.applyBulkScheduleImport(preview);
      expect(result.importedShifts, greaterThan(500));
      expect(result.importedSharedSchedules, 1);

      // Leap day 2028-02-29 rich override
      final leap = store.shiftsForDate('2028-02-29').single;
      expect(leap.overtimeMinutes, 120);
      expect(leap.extraPay, closeTo(1500.0, 0.001));
      expect(leap.notes, contains('Високосный'));

      // Shared schedule imported cleanly
      final father = store.sharedSchedules.firstWhere((s) => s.ownerName == 'Отец');
      expect(father.avatarColorValue & 0x00FFFFFF, 0x00BCD4);
      expect(father.entries.length, greaterThan(500));
      // Explicit null overrides cleared Jan 1 on father's schedule
      expect(father.entries.where((e) => e.dateKey == '2027-01-01'), isEmpty);
      expect(father.entries.where((e) => e.dateKey == '2028-01-01'), isEmpty);
      expect(father.entries.where((e) => e.dateKey == '2029-01-01'), isEmpty);
    });

    test('example_schedule.csv parses Cyrillic shifts and owner column', () {
      final raw = File('templates/example_schedule.csv').readAsStringSync();
      final store = SmenaStore.inMemory(seedDemo: false);
      final preview = ScheduleImportService.previewImport(
        raw,
        store,
        fileName: 'example_schedule.csv',
      );

      expect(preview.format, ScheduleImportFormat.csv);
      expect(preview.shifts.length, 5);
      expect(preview.sharedSchedules.length, 1);
      expect(preview.sharedSchedules.first.ownerName, 'Отец');
      expect(preview.sharedSchedules.first.entries.length, 4);

      store.applyBulkScheduleImport(preview);
      expect(store.shiftsForDate('2027-01-01').single.notes, 'Первая смена года');
      expect(store.sharedSchedules.single.ownerName, 'Отец');
    });
  });

  group('CSV BOM/semicolon, conflict modes, Undo & other formats', () {
    test('CSV supports UTF-8 BOM and semicolon delimiter', () {
      const csv = '\uFEFFдата;смена;начало;конец;заметка;цвет;владелец\n'
          '2027-02-01;Утро;07:00;15:00;Старт;#22C55E;\n'
          '2027-02-02;Утро;07:00;15:00;;#00BCD4;Коллега\n';
      final store = SmenaStore.inMemory(seedDemo: false);
      final preview = ScheduleImportService.previewImport(csv, store, fileName: 'test.csv');

      expect(preview.format, ScheduleImportFormat.csv);
      expect(preview.shifts.length, 1);
      expect(preview.shifts.single.templateName, 'Утро');
      expect(preview.shifts.single.customStartMinutes, 7 * 60);
      expect(preview.shifts.single.customEndMinutes, 15 * 60);
      expect(preview.sharedSchedules.single.ownerName, 'Коллега');
    });

    test('ImportConflictMode replaceRange, merge, and replaceAll + single Undo', () {
      final store = SmenaStore.inMemory(seedDemo: false);
      store.addShiftEntry(
        ShiftEntry(
          id: 'existing_before',
          dateKey: '2026-12-20',
          templateId: DefaultSeed.dayTemplateId,
          jobId: DefaultSeed.defaultJobId,
          createdAt: DateTime.utc(2026, 12, 20),
        ),
      );
      store.addShiftEntry(
        ShiftEntry(
          id: 'existing_in_range',
          dateKey: '2027-01-02',
          templateId: DefaultSeed.nightTemplateId,
          jobId: DefaultSeed.defaultJobId,
          createdAt: DateTime.utc(2027, 1, 2),
        ),
      );

      const jsonMerge = '''
{
  "format": "smena-schedule-v1",
  "days": {
    "2027-01-02": "День",
    "2027-01-03": "День"
  }
}
''';
      final preview = ScheduleImportService.previewImport(jsonMerge, store);

      // Merge keeps existing night shift on 2027-01-02 and adds day shift
      final undoBeforeMerge = store.undoCount;
      store.applyBulkScheduleImport(preview, mode: ImportConflictMode.merge);
      expect(store.shiftsForDate('2026-12-20').length, 1);
      expect(store.shiftsForDate('2027-01-02').length, 2);
      expect(store.shiftsForDate('2027-01-03').length, 1);
      expect(store.undoCount, undoBeforeMerge + 1);

      // Single Undo restores previous state completely
      store.undo();
      expect(store.shiftsForDate('2027-01-02').length, 1);
      expect(store.shiftsForDate('2027-01-02').single.templateId, DefaultSeed.nightTemplateId);
      expect(store.shiftsForDate('2027-01-03'), isEmpty);

      // replaceRange replaces 2027-01-02..2027-01-03 while keeping 2026-12-20
      store.applyBulkScheduleImport(preview, mode: ImportConflictMode.replaceRange);
      expect(store.shiftsForDate('2026-12-20').length, 1);
      expect(store.shiftsForDate('2027-01-02').single.templateId, DefaultSeed.dayTemplateId);
      store.undo();

      // replaceAll removes 2026-12-20 too
      store.applyBulkScheduleImport(preview, mode: ImportConflictMode.replaceAll);
      expect(store.shiftsForDate('2026-12-20'), isEmpty);
      expect(store.shiftsForDate('2027-01-02').length, 1);
      expect(store.shiftsForDate('2027-01-03').length, 1);
      store.undo();
      expect(store.shiftsForDate('2026-12-20').length, 1);
    });

    test('aiPromptTemplate returns non-empty RU & EN prompts mentioning smena-schedule-v1', () {
      final ru = ScheduleImportService.aiPromptTemplate('ru');
      final en = ScheduleImportService.aiPromptTemplate('en');
      expect(ru, contains('smena-schedule-v1'));
      expect(en, contains('smena-schedule-v1'));
      expect(ru.length, greaterThan(100));
      expect(en.length, greaterThan(100));
    });

    test('auto-detects .smena fullBackup and .ics schedule import', () {
      final source = SmenaStore.inMemory(seedDemo: true);
      final backupStr = BackupService.exportFullBackupJson(source);
      final target = SmenaStore.inMemory(seedDemo: false);
      final bkpPreview = ScheduleImportService.previewImport(
        backupStr,
        target,
        fileName: 'backup.smena',
      );
      expect(bkpPreview.format, ScheduleImportFormat.fullBackup);
      expect(bkpPreview.rawBackupJson, isNotNull);
      target.applyBulkScheduleImport(bkpPreview);
      expect(target.shiftEntries.length, source.shiftEntries.length);

      final icsStr = IcsService.exportToIcs(source);
      final icsTarget = SmenaStore.inMemory(seedDemo: false);
      final icsPreview = ScheduleImportService.previewImport(
        icsStr,
        icsTarget,
        fileName: 'calendar.ics',
      );
      expect(icsPreview.format, ScheduleImportFormat.ics);
      expect(icsPreview.hasContent, isTrue);
    });
  });
}
