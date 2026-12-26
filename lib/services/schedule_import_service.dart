import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../l10n/smena_l10n.dart';
import '../models/models.dart';
import '../state/smena_store.dart';
import 'ics_service.dart';

enum ImportConflictMode { replaceRange, merge, replaceAll }

enum ScheduleImportFormat { smenaScheduleJson, csv, ics, fullBackup }

@immutable
class ImportedTemplateSpec {
  const ImportedTemplateSpec({
    required this.name,
    String? shortLabel,
    this.colorValue,
    this.startMinutes = 540,
    this.endMinutes = 1080,
    this.isAllDay = false,
    this.unpaidBreakMinutes = 0,
    this.payType = PayType.hourly,
    this.hourlyRate,
    this.fixedPay = 0.0,
    this.overtimeMultiplier = 1.5,
    this.bonusPerShift = 0.0,
    this.iconKey = 'sun',
    this.jobName,
    this.notes = '',
    this.location = '',
  }) : shortLabel = shortLabel ?? name;

  final String name;
  final String shortLabel;
  final int? colorValue;
  final int startMinutes;
  final int endMinutes;
  final bool isAllDay;
  final int unpaidBreakMinutes;
  final PayType payType;
  final double? hourlyRate;
  final double fixedPay;
  final double overtimeMultiplier;
  final double bonusPerShift;
  final String iconKey;
  final String? jobName;
  final String notes;
  final String location;
}

@immutable
class ImportedShiftSpec {
  const ImportedShiftSpec({
    required this.dateKey,
    required this.templateName,
    this.jobName,
    this.customStartMinutes,
    this.customEndMinutes,
    this.customUnpaidBreakMinutes,
    this.overtimeMinutes = 0,
    this.extraPay = 0.0,
    this.notes = '',
    this.location = '',
    this.colorValue,
  });

  final String dateKey;
  final String templateName;
  final String? jobName;
  final int? customStartMinutes;
  final int? customEndMinutes;
  final int? customUnpaidBreakMinutes;
  final int overtimeMinutes;
  final double extraPay;
  final String notes;
  final String location;
  final int? colorValue;
}

@immutable
class ImportedSharedSpec {
  const ImportedSharedSpec({
    required this.ownerName,
    required this.avatarColorValue,
    this.entries = const [],
  });

  final String ownerName;
  final int avatarColorValue;
  final List<SharedScheduleEntry> entries;
}

@immutable
class ScheduleImportPreview {
  const ScheduleImportPreview({
    required this.format,
    required this.title,
    this.jobName,
    this.jobCurrency,
    this.jobHourlyRate,
    this.templates = const [],
    this.newTemplateNames = const [],
    this.shifts = const [],
    this.sharedSchedules = const [],
    this.rawBackupJson,
    this.startKey,
    this.endKey,
    this.clearDateKeys = const {},
    this.warnings = const [],
  });

  final ScheduleImportFormat format;
  final String title;
  final String? jobName;
  final String? jobCurrency;
  final double? jobHourlyRate;
  final List<ImportedTemplateSpec> templates;
  final List<String> newTemplateNames;
  final List<ImportedShiftSpec> shifts;
  final List<ImportedSharedSpec> sharedSchedules;
  final Map<String, dynamic>? rawBackupJson;
  final String? startKey;
  final String? endKey;
  final Set<String> clearDateKeys;
  final List<String> warnings;

  int get shiftCount => shifts.length;

  int get sharedEntryCount =>
      sharedSchedules.fold(0, (sum, s) => sum + s.entries.length);

  bool get hasContent =>
      rawBackupJson != null ||
      shifts.isNotEmpty ||
      sharedSchedules.isNotEmpty ||
      templates.isNotEmpty ||
      clearDateKeys.isNotEmpty;
}

@immutable
class ScheduleImportResult {
  const ScheduleImportResult({
    this.createdTemplates = 0,
    this.importedShifts = 0,
    this.importedSharedSchedules = 0,
    this.clearedShifts = 0,
    this.createdJob = false,
  });

  final int createdTemplates;
  final int importedShifts;
  final int importedSharedSchedules;
  final int clearedShifts;
  final bool createdJob;
}

class ScheduleImportService {
  static const int maxRuleDays = 3660;

  static const Set<String> _knownBackupKeys = {
    'jobs',
    'templates',
    'shiftEntries',
    'events',
    'calendars',
    'rotations',
    'reports',
    'sharedSchedules',
    'settings',
  };

  static const Set<String> _restTokens = {
    '',
    '-',
    '—',
    'off',
    'rest',
    'выходной',
    'вых',
    'нет',
    'none',
    'null',
  };

  static const List<int> _paletteValues = [
    0xFFFF5C72,
    0xFF6C8CFF,
    0xFFF4AF37,
    0xFF3E7BFA,
    0xFF34C759,
    0xFF30D5C8,
    0xFFAF52DE,
    0xFFFF9F0A,
    0xFFFF375F,
    0xFF5AC8FA,
    0xFFA2845E,
    0xFFFFD60A,
    0xFFBF5AF2,
    0xFF64D2FF,
    0xFF32ADE6,
    0xFF8E8E93,
  ];

  static ScheduleImportPreview previewImport(
    String content,
    SmenaStore store, {
    String? fileName,
  }) {
    final cleaned = _stripBom(content).trim();
    if (cleaned.isEmpty) {
      throw const FormatException('Import file is empty.');
    }

    final lowerName = (fileName ?? '').trim().toLowerCase();

    // 1. ICS detection
    final upperPrefix = cleaned.length > 200
        ? cleaned.substring(0, 200).toUpperCase()
        : cleaned.toUpperCase();
    if (lowerName.endsWith('.ics') ||
        upperPrefix.contains('BEGIN:VCALENDAR') ||
        upperPrefix.contains('BEGIN:VEVENT')) {
      return _previewIcs(cleaned, store, fileName: fileName);
    }

    // 2. JSON detection (full backup or smena-schedule-v1)
    if (cleaned.startsWith('{') ||
        lowerName.endsWith('.json') ||
        lowerName.endsWith('.smena')) {
      dynamic decoded;
      try {
        decoded = jsonDecode(cleaned);
      } catch (e) {
        if (lowerName.endsWith('.json') || lowerName.endsWith('.smena')) {
          throw FormatException('Invalid JSON: $e');
        }
        decoded = null;
      }

      if (decoded is Map) {
        final root = Map<String, dynamic>.from(decoded);
        if (_isFullBackup(root)) {
          return _previewFullBackup(root, fileName: fileName);
        }
        return _previewScheduleJson(root, store, fileName: fileName);
      }
      if (lowerName.endsWith('.json') || lowerName.endsWith('.smena')) {
        throw const FormatException('JSON root must be an object.');
      }
    }

    // 3. Fallback: CSV
    return _previewCsv(cleaned, store, fileName: fileName);
  }

  static Future<ScheduleImportResult> applyImport(
    ScheduleImportPreview preview,
    SmenaStore store, {
    ImportConflictMode mode = ImportConflictMode.replaceRange,
  }) async {
    return store.applyBulkScheduleImport(preview, mode: mode);
  }

  static String aiPromptTemplate(String localeCode) {
    if (localeCode != 'en') {
      return '''Сгенерируй график смен строго в формате JSON (`smena-schedule-v1`) для приложения Smena.
Верни только валидный JSON без лишнего текста и пояснений.

Схема:
{
  "format": "smena-schedule-v1",
  "title": "График 2/2 на 2027 год",
  "job": { "name": "Основная работа", "currency": "RUB", "hourlyRate": 500 },
  "templates": [
    {
      "name": "День",
      "short": "Д",
      "color": "#FF5C72",
      "start": "08:00",
      "end": "20:00",
      "breakMinutes": 60,
      "icon": "sun"
    },
    {
      "name": "Ночь",
      "short": "Н",
      "color": "#6C8CFF",
      "start": "20:00",
      "end": "08:00",
      "breakMinutes": 60,
      "icon": "moon"
    },
    {
      "name": "Отпуск",
      "short": "Отп",
      "color": "#F4AF37",
      "allDay": true,
      "icon": "palm"
    }
  ],
  "rules": [
    {
      "start": "2027-01-01",
      "end": "2027-12-31",
      "pattern": ["День", "День", null, null],
      "offset": 0
    }
  ],
  "days": {
    "2027-01-01": null,
    "2027-05-09": { "shift": "День", "extraPay": 2000, "notes": "Праздничная смена" }
  },
  "sharedSchedules": [
    {
      "ownerName": "Отец",
      "color": "#00BCD4",
      "rules": [
        { "start": "2027-01-01", "end": "2027-12-31", "pattern": ["Д", null, "Н", null] }
      ],
      "days": {}
    }
  ]
}

Правила:
- `pattern`: массив названий смен или `null` для выходного дня. Цикл повторяется на весь диапазон `start..end` (до 10 лет).
- `days`: точечные исключения поверх `rules`. Значение `null` удаляет смену на эту дату; строка ставит смену; объект задаёт смену с custom-временем/заметкой/доплатой; массив ставит несколько смен.
- `sharedSchedules`: графики родных или коллег (необязательно).
- Даты строго `YYYY-MM-DD`, время строго `HH:MM`, цвета `#RRGGBB`.

Мой график: [опиши свой график, даты, время, исключения и при необходимости графики коллег]''';
    }

    return '''Generate a shift schedule strictly as valid JSON (`smena-schedule-v1`) for the Smena app.
Return ONLY valid JSON with no extra commentary.

Schema:
{
  "format": "smena-schedule-v1",
  "title": "2027 2x2 Schedule",
  "job": { "name": "Main Job", "currency": "USD", "hourlyRate": 30 },
  "templates": [
    {
      "name": "Day",
      "short": "D",
      "color": "#FF5C72",
      "start": "08:00",
      "end": "20:00",
      "breakMinutes": 60,
      "icon": "sun"
    },
    {
      "name": "Night",
      "short": "N",
      "color": "#6C8CFF",
      "start": "20:00",
      "end": "08:00",
      "breakMinutes": 60,
      "icon": "moon"
    },
    {
      "name": "Vacation",
      "short": "Vac",
      "color": "#F4AF37",
      "allDay": true,
      "icon": "palm"
    }
  ],
  "rules": [
    {
      "start": "2027-01-01",
      "end": "2027-12-31",
      "pattern": ["Day", "Day", null, null],
      "offset": 0
    }
  ],
  "days": {
    "2027-01-01": null,
    "2027-07-04": { "shift": "Day", "extraPay": 100, "notes": "Holiday shift" }
  },
  "sharedSchedules": [
    {
      "ownerName": "Partner",
      "color": "#00BCD4",
      "rules": [
        { "start": "2027-01-01", "end": "2027-12-31", "pattern": ["D", null, "N", null] }
      ],
      "days": {}
    }
  ]
}

Rules:
- `pattern`: array of template names or `null` for rest days. Repeats across `start..end` (up to 10 years).
- `days`: explicit overrides on top of `rules`. `null` clears that day; string assigns a shift; object sets custom start/end/break/overtimeMinutes/extraPay/notes/location/color; array assigns multiple shifts.
- `sharedSchedules`: optional schedules for family/colleagues.
- Dates must be `YYYY-MM-DD`, times `HH:MM`, colors `#RRGGBB`.

My schedule: [describe your rotation, dates, shift times, exceptions, and any shared schedules]''';
  }

  // ---- Format Detection & Parsers ----

  static bool _isFullBackup(Map<String, dynamic> root) {
    final app = root['app']?.toString().toLowerCase();
    if (app == 'smena' && root['data'] is Map) {
      final data = Map<String, dynamic>.from(root['data'] as Map);
      return data.keys.any(_knownBackupKeys.contains);
    }
    if (root['format']?.toString().toLowerCase() == 'smena-schedule-v1') {
      return false;
    }
    if (root.containsKey('rules') || root.containsKey('days')) {
      return false;
    }
    final hasJobs = root['jobs'] is List;
    final hasTemplates = root['templates'] is List;
    final hasShiftEntries = root['shiftEntries'] is List;
    return hasShiftEntries && (hasJobs || hasTemplates);
  }

  static ScheduleImportPreview _previewFullBackup(
    Map<String, dynamic> root, {
    String? fileName,
  }) {
    final data = root['data'] is Map
        ? Map<String, dynamic>.from(root['data'] as Map)
        : root;

    final rawShifts = data['shiftEntries'];
    String? startKey;
    String? endKey;
    final shifts = <ImportedShiftSpec>[];
    if (rawShifts is List) {
      for (final item in rawShifts) {
        if (item is Map) {
          final dk = item['dateKey']?.toString() ?? '';
          if (DateKeyUtils.isValidDateKey(dk)) {
            startKey = _minKey(startKey, dk);
            endKey = _maxKey(endKey, dk);
            shifts.add(
              ImportedShiftSpec(
                dateKey: dk,
                templateName: item['templateId']?.toString() ?? '',
              ),
            );
          }
        }
      }
    }

    final sharedSchedules = <ImportedSharedSpec>[];
    final rawShared = data['sharedSchedules'];
    if (rawShared is List) {
      for (final item in rawShared) {
        if (item is Map) {
          final s = SharedSchedule.fromJson(Map<String, dynamic>.from(item));
          sharedSchedules.add(
            ImportedSharedSpec(
              ownerName: s.ownerName,
              avatarColorValue: s.avatarColorValue,
              entries: s.entries,
            ),
          );
        }
      }
    }

    return ScheduleImportPreview(
      format: ScheduleImportFormat.fullBackup,
      title: fileName ?? 'Smena Backup',
      shifts: shifts,
      sharedSchedules: sharedSchedules,
      rawBackupJson: data,
      startKey: startKey,
      endKey: endKey,
    );
  }

  static ScheduleImportPreview _previewScheduleJson(
    Map<String, dynamic> root,
    SmenaStore store, {
    String? fileName,
  }) {
    final warnings = <String>[];
    final title = _nonEmptyString(root['title']) ?? fileName ?? 'Schedule Import';

    // Optional job block
    String? jobName;
    String? jobCurrency;
    double? jobHourlyRate;
    final jobRaw = root['job'];
    if (jobRaw is Map) {
      jobName = _nonEmptyString(jobRaw['name']);
      jobCurrency = _nonEmptyString(jobRaw['currency'] ?? jobRaw['currencyCode']);
      jobHourlyRate = _toDouble(jobRaw['hourlyRate'] ?? jobRaw['defaultHourlyRate']);
    }

    // Templates block (also allow `shifts` alias if items look like template defs)
    final templates = <ImportedTemplateSpec>[];
    final templateMap = <String, ImportedTemplateSpec>{};
    final rawTemplates = root['templates'];
    if (rawTemplates is List) {
      for (final item in rawTemplates) {
        if (item is Map) {
          final spec = _parseTemplateSpec(
            Map<String, dynamic>.from(item),
            defaultJobName: jobName,
          );
          if (spec != null) {
            templates.add(spec);
            templateMap[spec.name.toLowerCase()] = spec;
            templateMap[spec.shortLabel.toLowerCase()] = spec;
          }
        }
      }
    }

    final rawShiftsAlias = root['shifts'];
    final hasExplicitShiftItems = <Map<String, dynamic>>[];
    if (rawShiftsAlias is List) {
      final looksLikeTemplates = rawShiftsAlias.isNotEmpty &&
          rawShiftsAlias.every((item) {
            if (item is! Map) return false;
            final hasDate = item.containsKey('date') || item.containsKey('dateKey');
            final hasDef = item.containsKey('start') ||
                item.containsKey('startMinutes') ||
                item.containsKey('color') ||
                item.containsKey('colorValue');
            return !hasDate && hasDef;
          });
      if (looksLikeTemplates && templates.isEmpty) {
        for (final item in rawShiftsAlias) {
          final spec = _parseTemplateSpec(
            Map<String, dynamic>.from(item as Map),
            defaultJobName: jobName,
          );
          if (spec != null) {
            templates.add(spec);
            templateMap[spec.name.toLowerCase()] = spec;
            templateMap[spec.shortLabel.toLowerCase()] = spec;
          }
        }
      } else {
        for (final item in rawShiftsAlias) {
          if (item is Map) {
            hasExplicitShiftItems.add(Map<String, dynamic>.from(item));
          }
        }
      }
    }

    // Expand rules into date -> List<ImportedShiftSpec>
    final byDate = <String, List<ImportedShiftSpec>>{};
    final clearDateKeys = <String>{};
    String? startKey;
    String? endKey;

    final rawRules = root['rules'];
    if (rawRules is List) {
      for (var i = 0; i < rawRules.length; i++) {
        final item = rawRules[i];
        if (item is! Map) continue;
        final rule = Map<String, dynamic>.from(item);
        _expandRuleInto(
          rule,
          target: byDate,
          defaultJobName: jobName,
          warnings: warnings,
          ruleLabel: 'rule #${i + 1}',
          onDate: (dk) {
            startKey = _minKey(startKey, dk);
            endKey = _maxKey(endKey, dk);
          },
        );
      }
    }

    // Explicit `shifts` array with `date` keys (append/override? add per date)
    for (final item in hasExplicitShiftItems) {
      final dk = _nonEmptyString(item['date'] ?? item['dateKey']);
      if (dk == null || !DateKeyUtils.isValidDateKey(dk)) {
        warnings.add('Skipped shift with invalid date: ${item['date'] ?? item['dateKey']}');
        continue;
      }
      final spec = _parseShiftObject(dk, item, defaultJobName: jobName);
      if (spec == null) {
        clearDateKeys.add(dk);
        byDate.remove(dk);
      } else {
        byDate.putIfAbsent(dk, () => <ImportedShiftSpec>[]).add(spec);
      }
      startKey = _minKey(startKey, dk);
      endKey = _maxKey(endKey, dk);
    }

    // Explicit `days` map OVERRIDES `rules` for that exact dateKey!
    final rawDays = root['days'];
    if (rawDays is Map) {
      rawDays.forEach((rawKey, rawValue) {
        final dk = rawKey.toString().trim();
        if (!DateKeyUtils.isValidDateKey(dk)) {
          warnings.add('Skipped invalid date key in days: "$dk"');
          return;
        }
        startKey = _minKey(startKey, dk);
        endKey = _maxKey(endKey, dk);

        // Explicit override replaces any rule shifts on this date
        byDate.remove(dk);
        clearDateKeys.remove(dk);

        if (rawValue == null) {
          clearDateKeys.add(dk);
          return;
        }
        if (rawValue is String) {
          final trimmed = rawValue.trim();
          if (_isRestToken(trimmed)) {
            clearDateKeys.add(dk);
            return;
          }
          byDate[dk] = [
            ImportedShiftSpec(
              dateKey: dk,
              templateName: trimmed,
              jobName: jobName,
            ),
          ];
          return;
        }
        if (rawValue is Map) {
          final spec = _parseShiftObject(
            dk,
            Map<String, dynamic>.from(rawValue),
            defaultJobName: jobName,
          );
          if (spec == null) {
            clearDateKeys.add(dk);
          } else {
            byDate[dk] = [spec];
          }
          return;
        }
        if (rawValue is List) {
          final dayShifts = <ImportedShiftSpec>[];
          for (final entry in rawValue) {
            if (entry == null) continue;
            if (entry is String) {
              final t = entry.trim();
              if (!_isRestToken(t)) {
                dayShifts.add(
                  ImportedShiftSpec(
                    dateKey: dk,
                    templateName: t,
                    jobName: jobName,
                  ),
                );
              }
            } else if (entry is Map) {
              final spec = _parseShiftObject(
                dk,
                Map<String, dynamic>.from(entry),
                defaultJobName: jobName,
              );
              if (spec != null) dayShifts.add(spec);
            }
          }
          if (dayShifts.isEmpty) {
            clearDateKeys.add(dk);
          } else {
            byDate[dk] = dayShifts;
          }
        }
      });
    }

    // Flatten shifts sorted chronologically
    final sortedDates = byDate.keys.toList()..sort();
    final shifts = <ImportedShiftSpec>[];
    for (final dk in sortedDates) {
      shifts.addAll(byDate[dk]!);
    }

    // Shared schedules
    final sharedSchedules = <ImportedSharedSpec>[];
    final rawShared = root['sharedSchedules'];
    if (rawShared is List) {
      for (var i = 0; i < rawShared.length; i++) {
        final item = rawShared[i];
        if (item is! Map) continue;
        final spec = _parseSharedSchedule(
          Map<String, dynamic>.from(item),
          parentTemplateMap: templateMap,
          warnings: warnings,
          fallbackColor: _paletteValues[(i + 5) % _paletteValues.length],
        );
        if (spec != null) {
          sharedSchedules.add(spec);
        }
      }
    }

    final newTemplateNames = _computeNewTemplateNames(
      store: store,
      templates: templates,
      shifts: shifts,
    );

    return ScheduleImportPreview(
      format: ScheduleImportFormat.smenaScheduleJson,
      title: title,
      jobName: jobName,
      jobCurrency: jobCurrency,
      jobHourlyRate: jobHourlyRate,
      templates: templates,
      newTemplateNames: newTemplateNames,
      shifts: shifts,
      sharedSchedules: sharedSchedules,
      startKey: startKey,
      endKey: endKey,
      clearDateKeys: clearDateKeys,
      warnings: warnings,
    );
  }

  static ScheduleImportPreview _previewCsv(
    String content,
    SmenaStore store, {
    String? fileName,
  }) {
    final warnings = <String>[];
    final lines = content
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .toList();

    if (lines.isEmpty) {
      throw const FormatException('CSV file has no rows.');
    }

    final delimiter = _detectCsvDelimiter(lines.first);
    final firstRow = _splitCsvLine(lines.first, delimiter);
    final headerMap = _parseCsvHeader(firstRow);
    final startRow = headerMap != null ? 1 : 0;

    final shifts = <ImportedShiftSpec>[];
    final sharedByOwner = <String, List<SharedScheduleEntry>>{};
    final sharedColors = <String, int>{};
    final clearDateKeys = <String>{};
    String? startKey;
    String? endKey;

    int col(String key, int fallback) => headerMap?[key] ?? fallback;

    for (var i = startRow; i < lines.length; i++) {
      final cols = _splitCsvLine(lines[i], delimiter);
      if (cols.isEmpty) continue;

      String cell(int idx) => (idx >= 0 && idx < cols.length) ? cols[idx].trim() : '';

      final dateIdx = col('date', 0);
      final shiftIdx = col('shift', 1);
      final startIdx = col('start', 2);
      final endIdx = col('end', 3);
      final notesIdx = col('notes', 4);
      final colorIdx = col('color', 5);
      final ownerIdx = col('owner', 6);
      final breakIdx = headerMap?['break'] ?? -1;
      final overtimeIdx = headerMap?['overtime'] ?? -1;
      final extraIdx = headerMap?['extra'] ?? -1;
      final locationIdx = headerMap?['location'] ?? -1;
      final jobIdx = headerMap?['job'] ?? -1;

      final dk = cell(dateIdx);
      if (!DateKeyUtils.isValidDateKey(dk)) {
        warnings.add('CSV row ${i + 1}: invalid date "$dk"');
        continue;
      }

      final shiftName = cell(shiftIdx);
      final owner = cell(ownerIdx);
      final customStart = _parseTimeMinutes(cell(startIdx));
      final customEnd = _parseTimeMinutes(cell(endIdx));
      final customBreak = breakIdx >= 0 ? _toInt(cell(breakIdx)) : null;
      final overtime = overtimeIdx >= 0 ? (_toInt(cell(overtimeIdx)) ?? 0) : 0;
      final extraPay = extraIdx >= 0 ? (_toDouble(cell(extraIdx)) ?? 0.0) : 0.0;
      final notes = cell(notesIdx);
      final location = locationIdx >= 0 ? cell(locationIdx) : '';
      final jobName = jobIdx >= 0 ? _nonEmptyString(cell(jobIdx)) : null;
      final parsedColor = _parseColor(cell(colorIdx));

      if (owner.isNotEmpty) {
        if (_isRestToken(shiftName)) continue;
        final ownerKey = owner.toLowerCase();
        final entryColor = parsedColor ??
            sharedColors[ownerKey] ??
            _paletteValues[(sharedByOwner.length + 5) % _paletteValues.length];
        sharedColors.putIfAbsent(ownerKey, () => entryColor);
        sharedByOwner.putIfAbsent(owner, () => <SharedScheduleEntry>[]).add(
          SharedScheduleEntry(
            dateKey: dk,
            label: shiftName,
            colorValue: entryColor,
            isAllDay: customStart == null && customEnd == null,
            startMinutes: customStart ?? 0,
            endMinutes: customEnd ?? 0,
          ),
        );
        continue;
      }

      startKey = _minKey(startKey, dk);
      endKey = _maxKey(endKey, dk);

      if (_isRestToken(shiftName)) {
        clearDateKeys.add(dk);
        continue;
      }

      shifts.add(
        ImportedShiftSpec(
          dateKey: dk,
          templateName: shiftName,
          jobName: jobName,
          customStartMinutes: customStart,
          customEndMinutes: customEnd,
          customUnpaidBreakMinutes: customBreak,
          overtimeMinutes: math.max(0, overtime),
          extraPay: extraPay,
          notes: notes,
          location: location,
          colorValue: parsedColor,
        ),
      );
    }

    final sharedSchedules = <ImportedSharedSpec>[];
    sharedByOwner.forEach((ownerName, entries) {
      entries.sort((a, b) => a.dateKey.compareTo(b.dateKey));
      sharedSchedules.add(
        ImportedSharedSpec(
          ownerName: ownerName,
          avatarColorValue:
              sharedColors[ownerName.toLowerCase()] ?? _paletteValues[5],
          entries: entries,
        ),
      );
    });

    final newTemplateNames = _computeNewTemplateNames(
      store: store,
      templates: const [],
      shifts: shifts,
    );

    return ScheduleImportPreview(
      format: ScheduleImportFormat.csv,
      title: fileName ?? 'CSV Import',
      newTemplateNames: newTemplateNames,
      shifts: shifts,
      sharedSchedules: sharedSchedules,
      startKey: startKey,
      endKey: endKey,
      clearDateKeys: clearDateKeys,
      warnings: warnings,
    );
  }

  static ScheduleImportPreview _previewIcs(
    String content,
    SmenaStore store, {
    String? fileName,
  }) {
    final entries = IcsService.parseIcsToSharedEntries(content);
    final shifts = <ImportedShiftSpec>[];
    final templateMap = <String, ImportedTemplateSpec>{};
    String? startKey;
    String? endKey;

    for (final e in entries) {
      if (!DateKeyUtils.isValidDateKey(e.dateKey)) continue;
      final label = e.label.trim().isNotEmpty ? e.label.trim() : 'Shift';
      startKey = _minKey(startKey, e.dateKey);
      endKey = _maxKey(endKey, e.dateKey);

      templateMap.putIfAbsent(
        label.toLowerCase(),
        () => ImportedTemplateSpec(
          name: label,
          shortLabel: label,
          colorValue: e.colorValue,
          isAllDay: e.isAllDay,
          startMinutes: e.isAllDay ? 0 : e.startMinutes,
          endMinutes: e.isAllDay ? 0 : e.endMinutes,
        ),
      );

      shifts.add(
        ImportedShiftSpec(
          dateKey: e.dateKey,
          templateName: label,
          customStartMinutes: e.isAllDay ? null : e.startMinutes,
          customEndMinutes: e.isAllDay ? null : e.endMinutes,
          colorValue: e.colorValue,
        ),
      );
    }

    final templates = templateMap.values.toList();
    final newTemplateNames = _computeNewTemplateNames(
      store: store,
      templates: templates,
      shifts: shifts,
    );

    return ScheduleImportPreview(
      format: ScheduleImportFormat.ics,
      title: fileName ?? 'ICS Import',
      templates: templates,
      newTemplateNames: newTemplateNames,
      shifts: shifts,
      startKey: startKey,
      endKey: endKey,
      warnings: entries.isEmpty
          ? const ['No VEVENT entries found in .ics file.']
          : const [],
    );
  }

  // ---- Internal Helpers ----

  static ImportedTemplateSpec? _parseTemplateSpec(
    Map<String, dynamic> map, {
    String? defaultJobName,
  }) {
    final name = _nonEmptyString(map['name'] ?? map['title'] ?? map['label']);
    if (name == null) return null;
    final shortLabel = _nonEmptyString(map['shortLabel'] ?? map['short']) ?? name;
    final isAllDay = _toBool(map['allDay'] ?? map['isAllDay']) ?? false;
    final start = _parseTimeMinutes(map['start'] ?? map['startMinutes']) ??
        (isAllDay ? 0 : 540);
    final end = _parseTimeMinutes(map['end'] ?? map['endMinutes']) ??
        (isAllDay ? 0 : 1080);
    final breakMin = math.max(
      0,
      _toInt(map['unpaidBreakMinutes'] ?? map['breakMinutes']) ?? 0,
    );
    final fixedPay = _toDouble(map['fixedPay']) ?? 0.0;
    final hourlyRate = _toDouble(map['hourlyRate']);
    final payTypeRaw = _nonEmptyString(map['payType']);
    final payType = payTypeRaw != null
        ? PayType.fromString(payTypeRaw)
        : (fixedPay > 0 && hourlyRate == null ? PayType.fixed : PayType.hourly);

    return ImportedTemplateSpec(
      name: name,
      shortLabel: shortLabel,
      colorValue: _parseColor(map['colorValue'] ?? map['color']),
      startMinutes: start.clamp(0, 1439),
      endMinutes: end.clamp(0, 1439),
      isAllDay: isAllDay,
      unpaidBreakMinutes: breakMin,
      payType: payType,
      hourlyRate: hourlyRate,
      fixedPay: fixedPay,
      overtimeMultiplier: _toDouble(map['overtimeMultiplier']) ?? 1.5,
      bonusPerShift: _toDouble(map['bonusPerShift']) ?? 0.0,
      iconKey: _nonEmptyString(map['iconKey'] ?? map['icon']) ?? 'sun',
      jobName: _nonEmptyString(map['jobName'] ?? map['job']) ?? defaultJobName,
      notes: (map['notes'] as String?) ?? '',
      location: (map['location'] as String?) ?? '',
    );
  }

  static ImportedShiftSpec? _parseShiftObject(
    String dateKey,
    Map<String, dynamic> map, {
    String? defaultJobName,
  }) {
    final shiftName = _nonEmptyString(
      map['shift'] ?? map['template'] ?? map['name'] ?? map['label'],
    );
    if (shiftName == null || _isRestToken(shiftName)) {
      return null;
    }
    return ImportedShiftSpec(
      dateKey: dateKey,
      templateName: shiftName,
      jobName: _nonEmptyString(map['jobName'] ?? map['job']) ?? defaultJobName,
      customStartMinutes: _parseTimeMinutes(
        map['customStartMinutes'] ?? map['start'],
      ),
      customEndMinutes: _parseTimeMinutes(
        map['customEndMinutes'] ?? map['end'],
      ),
      customUnpaidBreakMinutes: _toInt(
        map['customUnpaidBreakMinutes'] ?? map['breakMinutes'] ?? map['break'],
      ),
      overtimeMinutes: math.max(0, _toInt(map['overtimeMinutes']) ?? 0),
      extraPay: _toDouble(map['extraPay']) ?? 0.0,
      notes: (map['notes'] as String?) ?? '',
      location: (map['location'] as String?) ?? '',
      colorValue: _parseColor(map['colorValue'] ?? map['color']),
    );
  }

  static void _expandRuleInto(
    Map<String, dynamic> rule, {
    required Map<String, List<ImportedShiftSpec>> target,
    required String? defaultJobName,
    required List<String> warnings,
    required String ruleLabel,
    required void Function(String dateKey) onDate,
  }) {
    final start = _nonEmptyString(rule['start'] ?? rule['startDate']);
    final end = _nonEmptyString(rule['end'] ?? rule['endDate']);
    final patternRaw = rule['pattern'];
    if (start == null || !DateKeyUtils.isValidDateKey(start)) {
      warnings.add('Skipped $ruleLabel: invalid start date.');
      return;
    }
    if (end == null || !DateKeyUtils.isValidDateKey(end)) {
      warnings.add('Skipped $ruleLabel: invalid end date.');
      return;
    }
    if (patternRaw is! List || patternRaw.isEmpty) {
      warnings.add('Skipped $ruleLabel: empty pattern.');
      return;
    }

    var totalDays = DateKeyUtils.daysBetween(start, end);
    if (totalDays < 0) {
      warnings.add('Skipped $ruleLabel: end date is before start date.');
      return;
    }
    if (totalDays + 1 > maxRuleDays) {
      warnings.add(
        '$ruleLabel exceeded $maxRuleDays days (~10 years) and was clamped.',
      );
      totalDays = maxRuleDays - 1;
    }

    final offset = _toInt(rule['offset']) ?? 0;
    final ruleJob = _nonEmptyString(rule['job'] ?? rule['jobName']) ?? defaultJobName;
    final len = patternRaw.length;

    for (var i = 0; i <= totalDays; i++) {
      final dk = DateKeyUtils.addDays(start, i);
      onDate(dk);
      final idx = ((i + offset) % len + len) % len;
      final step = patternRaw[idx];
      if (step == null) continue;
      if (step is String) {
        final t = step.trim();
        if (_isRestToken(t)) continue;
        target[dk] = [
          ImportedShiftSpec(
            dateKey: dk,
            templateName: t,
            jobName: ruleJob,
          ),
        ];
      } else if (step is Map) {
        final spec = _parseShiftObject(
          dk,
          Map<String, dynamic>.from(step),
          defaultJobName: ruleJob,
        );
        if (spec != null) target[dk] = [spec];
      } else if (step is List) {
        final list = <ImportedShiftSpec>[];
        for (final sub in step) {
          if (sub is String && !_isRestToken(sub.trim())) {
            list.add(
              ImportedShiftSpec(
                dateKey: dk,
                templateName: sub.trim(),
                jobName: ruleJob,
              ),
            );
          } else if (sub is Map) {
            final spec = _parseShiftObject(
              dk,
              Map<String, dynamic>.from(sub),
              defaultJobName: ruleJob,
            );
            if (spec != null) list.add(spec);
          }
        }
        if (list.isNotEmpty) target[dk] = list;
      }
    }
  }

  static ImportedSharedSpec? _parseSharedSchedule(
    Map<String, dynamic> map, {
    required Map<String, ImportedTemplateSpec> parentTemplateMap,
    required List<String> warnings,
    required int fallbackColor,
  }) {
    final owner = _nonEmptyString(map['ownerName'] ?? map['owner'] ?? map['name']);
    if (owner == null) {
      warnings.add('Skipped sharedSchedule entry without ownerName.');
      return null;
    }
    final avatarColor =
        _parseColor(map['color'] ?? map['avatarColorValue']) ?? fallbackColor;

    // Local template lookup layered over parent templates
    final tplMap = Map<String, ImportedTemplateSpec>.from(parentTemplateMap);
    final rawTemplates = map['templates'];
    if (rawTemplates is List) {
      for (final item in rawTemplates) {
        if (item is Map) {
          final spec = _parseTemplateSpec(Map<String, dynamic>.from(item));
          if (spec != null) {
            tplMap[spec.name.toLowerCase()] = spec;
            tplMap[spec.shortLabel.toLowerCase()] = spec;
          }
        }
      }
    }

    final byDate = <String, List<SharedScheduleEntry>>{};

    // Raw entries array if supplied
    final rawEntries = map['entries'];
    if (rawEntries is List) {
      for (final item in rawEntries) {
        if (item is Map) {
          final entry = SharedScheduleEntry.fromJson(
            Map<String, dynamic>.from(item),
          );
          if (DateKeyUtils.isValidDateKey(entry.dateKey)) {
            byDate.putIfAbsent(entry.dateKey, () => []).add(entry);
          }
        }
      }
    }

    // Rules expansion
    final rawRules = map['rules'];
    if (rawRules is List) {
      for (var i = 0; i < rawRules.length; i++) {
        final r = rawRules[i];
        if (r is! Map) continue;
        final ruleShifts = <String, List<ImportedShiftSpec>>{};
        _expandRuleInto(
          Map<String, dynamic>.from(r),
          target: ruleShifts,
          defaultJobName: null,
          warnings: warnings,
          ruleLabel: 'shared "$owner" rule #${i + 1}',
          onDate: (_) {},
        );
        ruleShifts.forEach((dk, specs) {
          byDate[dk] = specs
              .map((s) => _toSharedEntry(s, tplMap, avatarColor))
              .toList();
        });
      }
    }

    // Explicit `days` override
    final rawDays = map['days'];
    if (rawDays is Map) {
      rawDays.forEach((rawKey, rawVal) {
        final dk = rawKey.toString().trim();
        if (!DateKeyUtils.isValidDateKey(dk)) return;
        byDate.remove(dk);
        if (rawVal == null) return;
        if (rawVal is String) {
          final t = rawVal.trim();
          if (_isRestToken(t)) return;
          byDate[dk] = [
            _toSharedEntry(
              ImportedShiftSpec(dateKey: dk, templateName: t),
              tplMap,
              avatarColor,
            ),
          ];
        } else if (rawVal is Map) {
          final spec = _parseShiftObject(dk, Map<String, dynamic>.from(rawVal));
          if (spec != null) {
            byDate[dk] = [_toSharedEntry(spec, tplMap, avatarColor)];
          }
        } else if (rawVal is List) {
          final list = <SharedScheduleEntry>[];
          for (final entry in rawVal) {
            if (entry is String && !_isRestToken(entry.trim())) {
              list.add(
                _toSharedEntry(
                  ImportedShiftSpec(dateKey: dk, templateName: entry.trim()),
                  tplMap,
                  avatarColor,
                ),
              );
            } else if (entry is Map) {
              final spec =
                  _parseShiftObject(dk, Map<String, dynamic>.from(entry));
              if (spec != null) {
                list.add(_toSharedEntry(spec, tplMap, avatarColor));
              }
            }
          }
          if (list.isNotEmpty) byDate[dk] = list;
        }
      });
    }

    final sortedDates = byDate.keys.toList()..sort();
    final entries = <SharedScheduleEntry>[];
    for (final dk in sortedDates) {
      entries.addAll(byDate[dk]!);
    }

    return ImportedSharedSpec(
      ownerName: owner,
      avatarColorValue: avatarColor,
      entries: entries,
    );
  }

  static SharedScheduleEntry _toSharedEntry(
    ImportedShiftSpec spec,
    Map<String, ImportedTemplateSpec> tplMap,
    int fallbackColor,
  ) {
    final tpl = tplMap[spec.templateName.toLowerCase()];
    final hasCustomTimes =
        spec.customStartMinutes != null || spec.customEndMinutes != null;
    final isAllDay = !hasCustomTimes && (tpl?.isAllDay ?? true);
    return SharedScheduleEntry(
      dateKey: spec.dateKey,
      label: tpl?.shortLabel ?? spec.templateName,
      colorValue: spec.colorValue ?? tpl?.colorValue ?? fallbackColor,
      isAllDay: isAllDay,
      startMinutes: isAllDay ? 0 : (spec.customStartMinutes ?? tpl?.startMinutes ?? 0),
      endMinutes: isAllDay ? 0 : (spec.customEndMinutes ?? tpl?.endMinutes ?? 0),
    );
  }

  static List<String> _computeNewTemplateNames({
    required SmenaStore store,
    required List<ImportedTemplateSpec> templates,
    required List<ImportedShiftSpec> shifts,
  }) {
    final existingKeys = <String>{};
    for (final t in store.templates) {
      existingKeys.add(t.name.trim().toLowerCase());
      existingKeys.add(t.shortLabel.trim().toLowerCase());
    }

    final seenNew = <String>{};
    final result = <String>[];

    void check(String rawName, [String? shortLabel]) {
      final name = rawName.trim();
      if (name.isEmpty) return;
      final lower = name.toLowerCase();
      final shortLower = shortLabel?.trim().toLowerCase();
      if (existingKeys.contains(lower) ||
          (shortLower != null && existingKeys.contains(shortLower))) {
        return;
      }
      if (seenNew.add(lower)) {
        result.add(name);
      }
    }

    for (final t in templates) {
      check(t.name, t.shortLabel);
    }
    for (final s in shifts) {
      check(s.templateName);
    }
    return result;
  }

  // ---- CSV Helpers ----

  static String _detectCsvDelimiter(String firstLine) {
    var commas = 0;
    var semis = 0;
    var inQuotes = false;
    for (var i = 0; i < firstLine.length; i++) {
      final ch = firstLine[i];
      if (ch == '"') {
        inQuotes = !inQuotes;
      } else if (!inQuotes) {
        if (ch == ',') commas++;
        if (ch == ';') semis++;
      }
    }
    return semis > commas ? ';' : ',';
  }

  static List<String> _splitCsvLine(String line, String delimiter) {
    final out = <String>[];
    final buf = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buf.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == delimiter && !inQuotes) {
        out.add(buf.toString());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    out.add(buf.toString());
    return out;
  }

  static Map<String, int>? _parseCsvHeader(List<String> row) {
    final map = <String, int>{};
    for (var i = 0; i < row.length; i++) {
      final h = row[i].trim().toLowerCase();
      switch (h) {
        case 'date':
        case 'дата':
        case 'datekey':
          map['date'] = i;
        case 'shift':
        case 'смена':
        case 'label':
        case 'template':
        case 'шаблон':
        case 'name':
          map['shift'] = i;
        case 'start':
        case 'начало':
        case 'start_time':
        case 'from':
          map['start'] = i;
        case 'end':
        case 'конец':
        case 'end_time':
        case 'to':
          map['end'] = i;
        case 'break':
        case 'перерыв':
        case 'breakminutes':
          map['break'] = i;
        case 'overtime':
        case 'переработка':
        case 'overtimeminutes':
          map['overtime'] = i;
        case 'extra':
        case 'extrapay':
        case 'доплата':
        case 'bonus':
          map['extra'] = i;
        case 'notes':
        case 'note':
        case 'заметки':
        case 'заметка':
        case 'comment':
          map['notes'] = i;
        case 'location':
        case 'место':
        case 'address':
          map['location'] = i;
        case 'color':
        case 'цвет':
          map['color'] = i;
        case 'owner':
        case 'владелец':
        case 'colleague':
        case 'коллега':
        case 'person':
          map['owner'] = i;
        case 'job':
        case 'работа':
          map['job'] = i;
      }
    }
    return (map.containsKey('date') || map.containsKey('shift')) ? map : null;
  }

  // ---- Primitive Parsers ----

  static String _stripBom(String input) =>
      input.startsWith('\uFEFF') ? input.substring(1) : input;

  static bool _isRestToken(String value) =>
      _restTokens.contains(value.trim().toLowerCase());

  static String? _nonEmptyString(Object? raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    return s.isEmpty ? null : s;
  }

  static bool? _toBool(Object? raw) {
    if (raw is bool) return raw;
    if (raw is num) return raw != 0;
    if (raw is String) {
      final s = raw.trim().toLowerCase();
      if (s == 'true' || s == '1' || s == 'yes' || s == 'да') return true;
      if (s == 'false' || s == '0' || s == 'no' || s == 'нет') return false;
    }
    return null;
  }

  static int? _toInt(Object? raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    final s = raw.toString().trim();
    if (s.isEmpty) return null;
    return int.tryParse(s) ?? double.tryParse(s.replaceAll(',', '.'))?.toInt();
  }

  static double? _toDouble(Object? raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    final s = raw.toString().trim().replaceAll(',', '.');
    if (s.isEmpty) return null;
    return double.tryParse(s);
  }

  static int? _parseTimeMinutes(Object? raw) {
    if (raw == null) return null;
    if (raw is num) {
      final v = raw.toInt();
      if (v >= 0 && v < 1440) return v;
      return null;
    }
    final s = raw.toString().trim();
    if (s.isEmpty) return null;
    final match = RegExp(r'^(\d{1,2})[:.](\d{2})$').firstMatch(s);
    if (match != null) {
      final h = int.tryParse(match.group(1)!);
      final m = int.tryParse(match.group(2)!);
      if (h != null && m != null && h >= 0 && h < 24 && m >= 0 && m < 60) {
        return h * 60 + m;
      }
      return null;
    }
    final asInt = int.tryParse(s);
    if (asInt != null && asInt >= 0 && asInt < 1440) return asInt;
    return null;
  }

  static int? _parseColor(Object? raw) {
    if (raw == null) return null;
    if (raw is int) {
      if ((raw & 0xFF000000) == 0 && raw <= 0xFFFFFF) {
        return 0xFF000000 | raw;
      }
      return raw;
    }
    var s = raw.toString().trim();
    if (s.isEmpty) return null;
    if (s.startsWith('0x') || s.startsWith('0X')) {
      final v = int.tryParse(s.substring(2), radix: 16);
      if (v == null) return null;
      return s.length <= 8 ? (0xFF000000 | v) : v;
    }
    s = s.replaceFirst('#', '');
    if (s.length == 3) {
      s = '${s[0]}${s[0]}${s[1]}${s[1]}${s[2]}${s[2]}';
    }
    if (s.length == 6) {
      return int.tryParse('FF$s', radix: 16);
    }
    if (s.length == 8) {
      return int.tryParse(s, radix: 16);
    }
    return null;
  }

  static String _minKey(String? current, String candidate) {
    if (current == null || candidate.compareTo(current) < 0) return candidate;
    return current;
  }

  static String _maxKey(String? current, String candidate) {
    if (current == null || candidate.compareTo(current) > 0) return candidate;
    return current;
  }
}
