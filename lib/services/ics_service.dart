import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/smena_l10n.dart';
import '../models/models.dart';
import '../state/smena_store.dart';

class IcsService {
  static String exportToIcs(
    SmenaStore store, {
    String? startKey,
    String? endKey,
    bool includeEvents = true,
  }) {
    final buf = StringBuffer();
    final stamp = _formatUtcTimestamp(DateTime.now().toUtc());

    void writeLine(String raw) {
      buf.write(_foldLine(raw));
      buf.write('\r\n');
    }

    writeLine('BEGIN:VCALENDAR');
    writeLine('VERSION:2.0');
    writeLine('PRODID:-//Smena//Shift Calendar//EN');
    writeLine('CALSCALE:GREGORIAN');
    writeLine('METHOD:PUBLISH');
    writeLine('X-WR-CALNAME:${_escapeText(store.l10n.appName)}');

    // Shifts
    for (final entry in store.shiftEntries) {
      if (startKey != null && entry.dateKey.compareTo(startKey) < 0) continue;
      if (endKey != null && entry.dateKey.compareTo(endKey) > 0) continue;

      final tpl = store.templateById(entry.templateId);
      final job = store.jobById(entry.jobId);
      if (tpl == null) continue;

      final hasCustomTimes =
          entry.customStartMinutes != null || entry.customEndMinutes != null;
      final isAllDay = !hasCustomTimes && tpl.isAllDay;
      final startMin = (entry.customStartMinutes ?? tpl.startMinutes).clamp(0, 1439);
      final endMin = (entry.customEndMinutes ?? tpl.endMinutes).clamp(0, 1439);

      writeLine('BEGIN:VEVENT');
      writeLine('UID:smena-shift-${_escapeUid(entry.id)}@smena.app');
      writeLine('DTSTAMP:$stamp');

      if (isAllDay) {
        final nextDay = DateKeyUtils.addDays(entry.dateKey, 1);
        writeLine('DTSTART;VALUE=DATE:${_compactDate(entry.dateKey)}');
        writeLine('DTEND;VALUE=DATE:${_compactDate(nextDay)}');
      } else {
        final endDateKey =
            endMin <= startMin ? DateKeyUtils.addDays(entry.dateKey, 1) : entry.dateKey;
        writeLine('DTSTART:${_formatLocalDateTime(entry.dateKey, startMin)}');
        writeLine('DTEND:${_formatLocalDateTime(endDateKey, endMin)}');
      }

      writeLine('SUMMARY:${_escapeText(tpl.name)}');
      final descParts = <String>[
        if (job != null && job.name.isNotEmpty) job.name,
        if (entry.notes.isNotEmpty) entry.notes,
        if (entry.notes.isEmpty && tpl.notes.isNotEmpty) tpl.notes,
      ];
      if (descParts.isNotEmpty) {
        writeLine('DESCRIPTION:${_escapeText(descParts.join('\n'))}');
      }
      final location = entry.location.isNotEmpty ? entry.location : tpl.location;
      if (location.isNotEmpty) {
        writeLine('LOCATION:${_escapeText(location)}');
      }
      writeLine('CATEGORIES:SHIFT');
      writeLine('X-SMENA-TYPE:SHIFT');
      writeLine('X-SMENA-COLOR:${_colorToHex(tpl.colorValue)}');
      writeLine('X-SMENA-SHORT:${_escapeText(tpl.shortLabel)}');
      writeLine('END:VEVENT');
    }

    // Calendar events
    if (includeEvents) {
      for (final evt in store.events) {
        if (startKey != null &&
            evt.recurrence == EventRecurrence.none &&
            evt.dateKey.compareTo(startKey) < 0) {
          continue;
        }
        if (endKey != null && evt.dateKey.compareTo(endKey) > 0) continue;

        writeLine('BEGIN:VEVENT');
        writeLine('UID:smena-event-${_escapeUid(evt.id)}@smena.app');
        writeLine('DTSTAMP:$stamp');

        if (evt.isAllDay) {
          final nextDay = DateKeyUtils.addDays(evt.dateKey, 1);
          writeLine('DTSTART;VALUE=DATE:${_compactDate(evt.dateKey)}');
          writeLine('DTEND;VALUE=DATE:${_compactDate(nextDay)}');
        } else {
          final s = evt.startMinutes.clamp(0, 1439);
          final e = evt.endMinutes.clamp(0, 1439);
          final endDateKey =
              e <= s ? DateKeyUtils.addDays(evt.dateKey, 1) : evt.dateKey;
          writeLine('DTSTART:${_formatLocalDateTime(evt.dateKey, s)}');
          writeLine('DTEND:${_formatLocalDateTime(endDateKey, e)}');
        }

        if (evt.recurrence != EventRecurrence.none) {
          final freq = evt.recurrence.name.toUpperCase();
          final untilKey = evt.recurrenceEndKey;
          if (untilKey != null && DateKeyUtils.isValidDateKey(untilKey)) {
            if (evt.isAllDay) {
              writeLine('RRULE:FREQ=$freq;UNTIL=${_compactDate(untilKey)}');
            } else {
              writeLine(
                'RRULE:FREQ=$freq;UNTIL=${_compactDate(untilKey)}T235959Z',
              );
            }
          } else {
            writeLine('RRULE:FREQ=$freq');
          }
        }

        writeLine('SUMMARY:${_escapeText(evt.title)}');
        if (evt.notes.isNotEmpty) {
          writeLine('DESCRIPTION:${_escapeText(evt.notes)}');
        }
        if (evt.location.isNotEmpty) {
          writeLine('LOCATION:${_escapeText(evt.location)}');
        }
        writeLine('CATEGORIES:EVENT');
        writeLine('X-SMENA-TYPE:EVENT');
        writeLine('X-SMENA-COLOR:${_colorToHex(evt.colorValue)}');
        writeLine('END:VEVENT');
      }
    }

    writeLine('END:VCALENDAR');
    return buf.toString();
  }

  static List<CalendarEvent> parseIcsEvents(
    String icsContent, {
    String calendarId = 'default',
  }) {
    final blocks = _extractVEventBlocks(icsContent);
    final events = <CalendarEvent>[];
    var seq = 0;

    for (final props in blocks) {
      final parsed = _parseVEvent(props);
      if (parsed == null) continue;
      seq++;
      events.add(
        CalendarEvent(
          id: parsed.uid.isNotEmpty ? parsed.uid : 'ics_evt_$seq',
          calendarId: calendarId,
          title: parsed.summary,
          dateKey: parsed.dateKey,
          isAllDay: parsed.isAllDay,
          startMinutes: parsed.startMinutes,
          endMinutes: parsed.endMinutes,
          recurrence: parsed.recurrence,
          recurrenceEndKey: parsed.recurrenceEndKey,
          notes: parsed.description,
          location: parsed.location,
          colorValue: parsed.colorValue,
        ),
      );
    }
    return events;
  }

  static List<SharedScheduleEntry> parseIcsToSharedEntries(String icsContent) {
    final blocks = _extractVEventBlocks(icsContent);
    final entries = <SharedScheduleEntry>[];

    for (final props in blocks) {
      final parsed = _parseVEvent(props);
      if (parsed == null) continue;

      final label =
          parsed.shortLabel.isNotEmpty ? parsed.shortLabel : parsed.summary;

      if (parsed.recurrence == EventRecurrence.none) {
        entries.add(
          SharedScheduleEntry(
            dateKey: parsed.dateKey,
            label: label,
            colorValue: parsed.colorValue,
            isAllDay: parsed.isAllDay,
            startMinutes: parsed.startMinutes,
            endMinutes: parsed.endMinutes,
          ),
        );
      } else {
        // Expand recurring events safely up to 180 days or recurrenceEndKey.
        final hardCap = DateKeyUtils.addDays(parsed.dateKey, 180);
        final endKey = (parsed.recurrenceEndKey != null &&
                parsed.recurrenceEndKey!.compareTo(hardCap) < 0)
            ? parsed.recurrenceEndKey!
            : hardCap;
        var cursor = parsed.dateKey;
        var count = 0;
        while (cursor.compareTo(endKey) <= 0 && count < 180) {
          entries.add(
            SharedScheduleEntry(
              dateKey: cursor,
              label: label,
              colorValue: parsed.colorValue,
              isAllDay: parsed.isAllDay,
              startMinutes: parsed.startMinutes,
              endMinutes: parsed.endMinutes,
            ),
          );
          count++;
          cursor = switch (parsed.recurrence) {
            EventRecurrence.daily => DateKeyUtils.addDays(cursor, 1),
            EventRecurrence.weekly => DateKeyUtils.addDays(cursor, 7),
            EventRecurrence.monthly => DateKeyUtils.addMonths(cursor, 1),
            EventRecurrence.yearly => DateKeyUtils.addMonths(cursor, 12),
            EventRecurrence.none => DateKeyUtils.addDays(endKey, 1),
          };
        }
      }
    }

    entries.sort((a, b) => a.dateKey.compareTo(b.dateKey));
    return entries;
  }

  static Future<void> shareIcs(
    SmenaStore store, {
    String? startKey,
    String? endKey,
    bool includeEvents = true,
    String fileName = 'smena-schedule.ics',
  }) async {
    final content = exportToIcs(
      store,
      startKey: startKey,
      endKey: endKey,
      includeEvents: includeEvents,
    );
    var safeName = fileName.trim().replaceAll(RegExp(r'[\\/:*?"<>|]+'), '_');
    if (safeName.isEmpty) safeName = 'smena-schedule.ics';
    if (!safeName.toLowerCase().endsWith('.ics')) safeName = '$safeName.ics';

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$safeName');
    await file.writeAsString(content, encoding: utf8, flush: true);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'text/calendar', name: safeName)],
      subject: safeName,
    );
  }

  // ---- Internal helpers ----

  static List<Map<String, ({String params, String value})>> _extractVEventBlocks(
    String icsContent,
  ) {
    final unfolded = _unfoldLines(icsContent);
    final blocks = <Map<String, ({String params, String value})>>[];
    Map<String, ({String params, String value})>? current;

    for (final line in unfolded) {
      final upper = line.trim().toUpperCase();
      if (upper == 'BEGIN:VEVENT') {
        current = {};
        continue;
      }
      if (upper == 'END:VEVENT') {
        if (current != null) blocks.add(current);
        current = null;
        continue;
      }
      if (current == null) continue;

      final colonIdx = line.indexOf(':');
      if (colonIdx <= 0) continue;
      final head = line.substring(0, colonIdx);
      final value = line.substring(colonIdx + 1);
      final semiIdx = head.indexOf(';');
      final name =
          (semiIdx >= 0 ? head.substring(0, semiIdx) : head).toUpperCase();
      final params = semiIdx >= 0 ? head.substring(semiIdx + 1) : '';
      current[name] = (params: params, value: value);
    }
    return blocks;
  }

  static _ParsedIcsEvent? _parseVEvent(
    Map<String, ({String params, String value})> props,
  ) {
    final dtStartProp = props['DTSTART'];
    if (dtStartProp == null) return null;

    final startParsed = _parseIcsDate(dtStartProp.params, dtStartProp.value);
    if (startParsed == null) return null;

    var endMinutes = startParsed.isAllDay ? 0 : (startParsed.minutes + 60) % 1440;
    final dtEndProp = props['DTEND'];
    if (dtEndProp != null && !startParsed.isAllDay) {
      final endParsed = _parseIcsDate(dtEndProp.params, dtEndProp.value);
      if (endParsed != null && !endParsed.isAllDay) {
        endMinutes = endParsed.minutes;
      }
    }

    var recurrence = EventRecurrence.none;
    String? recurrenceEndKey;
    final rruleProp = props['RRULE'];
    if (rruleProp != null) {
      for (final part in rruleProp.value.split(';')) {
        final eq = part.indexOf('=');
        if (eq <= 0) continue;
        final k = part.substring(0, eq).toUpperCase();
        final v = part.substring(eq + 1).trim();
        if (k == 'FREQ') {
          recurrence = EventRecurrence.fromString(v.toLowerCase());
        } else if (k == 'UNTIL') {
          final m = RegExp(r'^(\d{4})(\d{2})(\d{2})').firstMatch(v);
          if (m != null) {
            final dk = '${m.group(1)}-${m.group(2)}-${m.group(3)}';
            if (DateKeyUtils.isValidDateKey(dk)) {
              recurrenceEndKey = dk;
            }
          }
        }
      }
    }

    final uid = props['UID']?.value.trim() ?? '';
    final summary = _unescapeText(props['SUMMARY']?.value ?? '').trim();
    final description = _unescapeText(props['DESCRIPTION']?.value ?? '').trim();
    final location = _unescapeText(props['LOCATION']?.value ?? '').trim();
    final shortLabel = _unescapeText(props['X-SMENA-SHORT']?.value ?? '').trim();
    final colorRaw = props['X-SMENA-COLOR']?.value.trim();
    final colorValue = _parseHexColorOrDefault(colorRaw, 0xFF3E7BFA);

    return _ParsedIcsEvent(
      uid: uid,
      summary: summary.isEmpty ? 'Event' : summary,
      shortLabel: shortLabel,
      description: description,
      location: location,
      dateKey: startParsed.dateKey,
      isAllDay: startParsed.isAllDay,
      startMinutes: startParsed.minutes,
      endMinutes: endMinutes,
      recurrence: recurrence,
      recurrenceEndKey: recurrenceEndKey,
      colorValue: colorValue,
    );
  }

  static ({String dateKey, bool isAllDay, int minutes})? _parseIcsDate(
    String params,
    String rawValue,
  ) {
    final val = rawValue.trim();
    final isDateParam = params.toUpperCase().contains('VALUE=DATE') &&
        !params.toUpperCase().contains('VALUE=DATE-TIME');

    final dateMatch = RegExp(r'^(\d{4})(\d{2})(\d{2})$').firstMatch(val);
    if (dateMatch != null || isDateParam) {
      final m = RegExp(r'^(\d{4})(\d{2})(\d{2})').firstMatch(val);
      if (m == null) return null;
      final dk = '${m.group(1)}-${m.group(2)}-${m.group(3)}';
      if (!DateKeyUtils.isValidDateKey(dk)) return null;
      return (dateKey: dk, isAllDay: true, minutes: 0);
    }

    final dtMatch = RegExp(
      r'^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})(\d{2})?(Z)?$',
    ).firstMatch(val);
    if (dtMatch == null) return null;

    final year = int.parse(dtMatch.group(1)!);
    final month = int.parse(dtMatch.group(2)!);
    final day = int.parse(dtMatch.group(3)!);
    final hour = int.parse(dtMatch.group(4)!);
    final minute = int.parse(dtMatch.group(5)!);
    final isUtc = dtMatch.group(7) == 'Z';

    if (isUtc) {
      final local = DateTime.utc(year, month, day, hour, minute).toLocal();
      return (
        dateKey: DateKeyUtils.toDateKey(local),
        isAllDay: false,
        minutes: (local.hour * 60 + local.minute).clamp(0, 1439),
      );
    }

    final dk = DateKeyUtils.toDateKey(DateTime.utc(year, month, day));
    if (!DateKeyUtils.isValidDateKey(dk)) return null;
    return (
      dateKey: dk,
      isAllDay: false,
      minutes: (hour * 60 + minute).clamp(0, 1439),
    );
  }

  static List<String> _unfoldLines(String content) {
    final rawLines = content.replaceAll('\r\n', '\n').replaceAll('\r', '\n').split('\n');
    final unfolded = <String>[];
    for (final line in rawLines) {
      if (line.isEmpty) continue;
      if ((line.startsWith(' ') || line.startsWith('\t')) &&
          unfolded.isNotEmpty) {
        unfolded[unfolded.length - 1] += line.substring(1);
      } else {
        unfolded.add(line);
      }
    }
    return unfolded;
  }

  /// RFC 5545 line folding at max 75 UTF-8 octets without breaking code points.
  static String _foldLine(String line) {
    const maxBytes = 75;
    final bytes = utf8.encode(line);
    if (bytes.length <= maxBytes) return line;

    final out = StringBuffer();
    final runes = line.runes.toList();
    var currentBytes = 0;
    var isFirstLine = true;

    for (final rune in runes) {
      final ch = String.fromCharCode(rune);
      final chBytes = utf8.encode(ch).length;
      final limit = isFirstLine ? maxBytes : maxBytes - 1;
      if (currentBytes + chBytes > limit && currentBytes > 0) {
        out.write('\r\n ');
        currentBytes = 0;
        isFirstLine = false;
      }
      out.write(ch);
      currentBytes += chBytes;
    }
    return out.toString();
  }

  static String _escapeText(String input) {
    return input
        .replaceAll('\\', '\\\\')
        .replaceAll(';', '\\;')
        .replaceAll(',', '\\,')
        .replaceAll('\r\n', '\\n')
        .replaceAll('\n', '\\n')
        .replaceAll('\r', '\\n');
  }

  static String _unescapeText(String input) {
    final out = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final ch = input[i];
      if (ch == '\\' && i + 1 < input.length) {
        final next = input[i + 1];
        switch (next) {
          case 'n':
          case 'N':
            out.write('\n');
          case ';':
            out.write(';');
          case ',':
            out.write(',');
          case '\\':
            out.write('\\');
          default:
            out.write(next);
        }
        i++;
      } else {
        out.write(ch);
      }
    }
    return out.toString();
  }

  static String _escapeUid(String uid) =>
      uid.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');

  static String _compactDate(String dateKey) => dateKey.replaceAll('-', '');

  static String _formatLocalDateTime(String dateKey, int minutes) {
    final norm = ((minutes % 1440) + 1440) % 1440;
    final h = (norm ~/ 60).toString().padLeft(2, '0');
    final m = (norm % 60).toString().padLeft(2, '0');
    return '${_compactDate(dateKey)}T$h${m}00';
  }

  static String _formatUtcTimestamp(DateTime dt) {
    final u = dt.toUtc();
    return '${u.year.toString().padLeft(4, '0')}'
        '${u.month.toString().padLeft(2, '0')}'
        '${u.day.toString().padLeft(2, '0')}T'
        '${u.hour.toString().padLeft(2, '0')}'
        '${u.minute.toString().padLeft(2, '0')}'
        '${u.second.toString().padLeft(2, '0')}Z';
  }

  static String _colorToHex(int argb) {
    final rgb = argb & 0x00FFFFFF;
    return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  static int _parseHexColorOrDefault(String? raw, int fallback) {
    if (raw == null || raw.isEmpty) return fallback;
    final cleaned = raw.replaceAll('#', '').trim();
    if (cleaned.length == 6) {
      final v = int.tryParse('FF$cleaned', radix: 16);
      if (v != null) return v;
    } else if (cleaned.length == 8) {
      final v = int.tryParse(cleaned, radix: 16);
      if (v != null) return v;
    }
    return fallback;
  }
}

class _ParsedIcsEvent {
  const _ParsedIcsEvent({
    required this.uid,
    required this.summary,
    required this.shortLabel,
    required this.description,
    required this.location,
    required this.dateKey,
    required this.isAllDay,
    required this.startMinutes,
    required this.endMinutes,
    required this.recurrence,
    required this.recurrenceEndKey,
    required this.colorValue,
  });

  final String uid;
  final String summary;
  final String shortLabel;
  final String description;
  final String location;
  final String dateKey;
  final bool isAllDay;
  final int startMinutes;
  final int endMinutes;
  final EventRecurrence recurrence;
  final String? recurrenceEndKey;
  final int colorValue;
}
