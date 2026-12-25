import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

import '../l10n/smena_l10n.dart';
import '../models/models.dart';
import '../state/smena_store.dart';

class BackupService {
  static const String invitePrefix = 'SMENA1:';
  static const Uuid _uuid = Uuid();

  static const Set<String> _knownStoreKeys = {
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

  static String exportFullBackupJson(SmenaStore store) {
    final payload = <String, dynamic>{
      'schemaVersion': 1,
      'app': 'Smena',
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'data': store.toJson(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static Future<void> shareFullBackup(SmenaStore store) async {
    final jsonStr = exportFullBackupJson(store);
    final fileName = 'smena-backup-${DateKeyUtils.todayKey()}.smena';
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(jsonStr, encoding: utf8, flush: true);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/json', name: fileName)],
      subject: fileName,
    );
  }

  static Future<bool> importFullBackupFromJson(
    SmenaStore store,
    String jsonStr,
  ) async {
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded is! Map) return false;
      final root = Map<String, dynamic>.from(decoded);

      Map<String, dynamic> storeMap;
      if (root['data'] is Map) {
        storeMap = Map<String, dynamic>.from(root['data'] as Map);
      } else {
        storeMap = root;
      }

      final hasKnownKey = storeMap.keys.any(_knownStoreKeys.contains);
      if (!hasKnownKey) return false;

      store.loadFromJson(storeMap, persist: true, clearUndo: true);
      return true;
    } catch (_) {
      return false;
    }
  }

  static String createInviteCode(
    SmenaStore store, {
    required String ownerName,
    required int avatarColorValue,
    String? startKey,
    String? endKey,
  }) {
    final today = DateKeyUtils.todayKey();
    final rangeStart = startKey ?? DateKeyUtils.addMonths(today, -1);
    final rangeEnd = endKey ?? DateKeyUtils.addMonths(today, 6);

    final shifts = store.shiftsInRange(rangeStart, rangeEnd, onlyVisibleJobs: true);
    final compactEntries = <List<Object>>[];

    for (final shift in shifts) {
      final tpl = store.templateById(shift.templateId);
      if (tpl == null) continue;
      final hasCustom =
          shift.customStartMinutes != null || shift.customEndMinutes != null;
      final isAllDay = !hasCustom && tpl.isAllDay;
      final startMin = shift.customStartMinutes ?? tpl.startMinutes;
      final endMin = shift.customEndMinutes ?? tpl.endMinutes;
      compactEntries.add([
        shift.dateKey,
        tpl.shortLabel,
        tpl.colorValue,
        isAllDay ? 1 : 0,
        isAllDay ? 0 : startMin,
        isAllDay ? 0 : endMin,
      ]);
    }

    final payload = <String, dynamic>{
      'v': 1,
      'app': 'Smena',
      'type': 'invite',
      'owner': ownerName.trim(),
      'color': avatarColorValue,
      'entries': compactEntries,
    };

    final jsonBytes = utf8.encode(jsonEncode(payload));
    final compressed = gzip.encode(jsonBytes);
    final encoded = base64UrlEncode(compressed).replaceAll('=', '');
    return '$invitePrefix$encoded';
  }

  static SharedSchedule parseInviteCodeOrJson(String input) {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Empty invite code or JSON payload.');
    }

    String jsonText;
    if (trimmed.startsWith(invitePrefix)) {
      final b64Raw = trimmed.substring(invitePrefix.length).trim();
      if (b64Raw.isEmpty) {
        throw const FormatException('Invite code is empty after SMENA1: prefix.');
      }
      try {
        final normalized = base64Url.normalize(b64Raw);
        final compressed = base64Url.decode(normalized);
        final decompressed = gzip.decode(compressed);
        jsonText = utf8.decode(decompressed);
      } catch (e) {
        throw FormatException('Invalid compressed invite code: $e');
      }
    } else {
      jsonText = trimmed;
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(jsonText);
    } catch (e) {
      throw FormatException('Invalid JSON in schedule invite: $e');
    }

    if (decoded is! Map) {
      throw const FormatException('Schedule invite JSON must be an object.');
    }

    final map = Map<String, dynamic>.from(decoded);

    // Format 1: Compact SMENA1 invite payload.
    if (map['type'] == 'invite' || (map.containsKey('owner') && map['entries'] is List)) {
      final owner = ((map['owner'] ?? map['ownerName']) as String?)?.trim() ?? '';
      final color = ((map['color'] ?? map['avatarColorValue']) as num?)?.toInt() ??
          0xFF6C8CFF;
      final rawEntries = map['entries'];
      if (rawEntries is! List) {
        throw const FormatException('Invite payload is missing entries list.');
      }
      final entries = _parseEntriesList(rawEntries);
      return SharedSchedule(
        id: 'shr_${_uuid.v4()}',
        ownerName: owner.isNotEmpty ? owner : 'Colleague',
        avatarColorValue: color,
        isVisible: true,
        importedAt: DateTime.now().toUtc(),
        entries: entries,
      );
    }

    // Format 2: SharedSchedule.toJson() payload.
    if (map['entries'] is List) {
      final parsed = SharedSchedule.fromJson(map);
      return parsed.copyWith(
        id: parsed.id.isNotEmpty ? parsed.id : 'shr_${_uuid.v4()}',
        ownerName: parsed.ownerName.isNotEmpty ? parsed.ownerName : 'Colleague',
        importedAt: DateTime.now().toUtc(),
      );
    }

    // Format 3: Full backup (wrapped `{data: ...}` or raw store JSON).
    final storeData = map['data'] is Map
        ? Map<String, dynamic>.from(map['data'] as Map)
        : map;
    if (storeData['shiftEntries'] is List) {
      return _sharedScheduleFromBackup(storeData);
    }

    throw const FormatException(
      'Unrecognized Smena invite or backup format.',
    );
  }

  static Future<void> shareInviteFile(
    SmenaStore store, {
    required String ownerName,
    required int avatarColorValue,
    String? startKey,
    String? endKey,
  }) async {
    final code = createInviteCode(
      store,
      ownerName: ownerName,
      avatarColorValue: avatarColorValue,
      startKey: startKey,
      endKey: endKey,
    );
    final fileName = 'smena-invite-${DateKeyUtils.todayKey()}.smena-invite';
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(code, encoding: utf8, flush: true);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/plain', name: fileName)],
      subject: ownerName.isNotEmpty ? '$ownerName — Smena' : fileName,
    );
  }

  static List<SharedScheduleEntry> _parseEntriesList(List<dynamic> rawEntries) {
    final entries = <SharedScheduleEntry>[];
    for (final item in rawEntries) {
      if (item is List && item.length >= 3) {
        final dateKey = item[0]?.toString() ?? '';
        if (!DateKeyUtils.isValidDateKey(dateKey)) continue;
        final label = item[1]?.toString() ?? '';
        final colorValue = (item[2] as num?)?.toInt() ?? 0xFF6C8CFF;
        final isAllDay = item.length > 3 &&
            (item[3] == 1 || item[3] == true || item[3] == '1');
        final startMin = item.length > 4 ? ((item[4] as num?)?.toInt() ?? 0) : 0;
        final endMin = item.length > 5 ? ((item[5] as num?)?.toInt() ?? 0) : 0;
        entries.add(
          SharedScheduleEntry(
            dateKey: dateKey,
            label: label,
            colorValue: colorValue,
            isAllDay: isAllDay,
            startMinutes: startMin.clamp(0, 1439),
            endMinutes: endMin.clamp(0, 1439),
          ),
        );
      } else if (item is Map) {
        final entry = SharedScheduleEntry.fromJson(
          Map<String, dynamic>.from(item),
        );
        if (DateKeyUtils.isValidDateKey(entry.dateKey)) {
          entries.add(entry);
        }
      }
    }
    return entries;
  }

  static SharedSchedule _sharedScheduleFromBackup(Map<String, dynamic> data) {
    final templatesById = <String, ShiftTemplate>{};
    final rawTemplates = data['templates'];
    if (rawTemplates is List) {
      for (final item in rawTemplates) {
        if (item is Map) {
          final tpl = ShiftTemplate.fromJson(Map<String, dynamic>.from(item));
          templatesById[tpl.id] = tpl;
        }
      }
    }

    final entries = <SharedScheduleEntry>[];
    final rawShifts = data['shiftEntries'];
    if (rawShifts is List) {
      for (final item in rawShifts) {
        if (item is! Map) continue;
        final shift = ShiftEntry.fromJson(Map<String, dynamic>.from(item));
        if (!DateKeyUtils.isValidDateKey(shift.dateKey)) continue;
        final tpl = templatesById[shift.templateId];
        final hasCustom =
            shift.customStartMinutes != null || shift.customEndMinutes != null;
        final isAllDay = !hasCustom && (tpl?.isAllDay ?? true);
        entries.add(
          SharedScheduleEntry(
            dateKey: shift.dateKey,
            label: tpl?.shortLabel ?? shift.templateId,
            colorValue: tpl?.colorValue ?? 0xFF6C8CFF,
            isAllDay: isAllDay,
            startMinutes: isAllDay
                ? 0
                : (shift.customStartMinutes ?? tpl?.startMinutes ?? 0),
            endMinutes: isAllDay
                ? 0
                : (shift.customEndMinutes ?? tpl?.endMinutes ?? 0),
          ),
        );
      }
    }

    return SharedSchedule(
      id: 'shr_${_uuid.v4()}',
      ownerName: 'Backup Schedule',
      avatarColorValue: 0xFF6C8CFF,
      isVisible: true,
      importedAt: DateTime.now().toUtc(),
      entries: entries,
    );
  }
}
