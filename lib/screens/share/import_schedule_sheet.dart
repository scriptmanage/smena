import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/shared_schedule.dart';
import '../../services/backup_service.dart';
import '../../services/ics_service.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

Future<void> showImportScheduleSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const ImportScheduleSheet(),
  );
}

class ImportScheduleSheet extends StatefulWidget {
  const ImportScheduleSheet({super.key});

  @override
  State<ImportScheduleSheet> createState() => _ImportScheduleSheetState();
}

class _ImportScheduleSheetState extends State<ImportScheduleSheet> {
  final TextEditingController _inputController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  SharedSchedule? _parsed;
  int _avatarColorValue = const Color(0xFF34C759).toARGB32();
  String? _error;
  bool _picking = false;

  @override
  void dispose() {
    _inputController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _parseContent(String raw, {String? fileName}) {
    final store = context.read<SmenaStore>();
    final l10n = store.l10n;
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _error = l10n.isRu
            ? 'Вставьте код приглашения или выберите файл'
            : 'Paste an invite code or pick a file';
        _parsed = null;
      });
      return;
    }

    try {
      SharedSchedule schedule;
      final isIcs = (fileName?.toLowerCase().endsWith('.ics') ?? false) ||
          trimmed.toUpperCase().contains('BEGIN:VCALENDAR');
      if (isIcs) {
        final entries = IcsService.parseIcsToSharedEntries(trimmed);
        if (entries.isEmpty) {
          throw FormatException(
            l10n.isRu
                ? 'В файле .ics не найдено событий'
                : 'No events found in .ics file',
          );
        }
        final fallbackName = fileName != null
            ? fileName.replaceAll(RegExp(r'\.ics$', caseSensitive: false), '')
            : (l10n.isRu ? 'Импорт (.ics)' : 'Imported (.ics)');
        schedule = SharedSchedule(
          id: '',
          ownerName: fallbackName,
          avatarColorValue: _avatarColorValue,
          importedAt: DateTime.now().toUtc(),
          entries: entries,
        );
      } else {
        schedule = BackupService.parseInviteCodeOrJson(trimmed);
      }

      setState(() {
        _parsed = schedule;
        _nameController.text = schedule.ownerName.isNotEmpty
            ? schedule.ownerName
            : (l10n.isRu ? 'Коллега' : 'Colleague');
        _avatarColorValue = schedule.avatarColorValue;
        _error = null;
      });
    } catch (e) {
      setState(() {
        _parsed = null;
        _error = l10n.isRu
            ? 'Не удалось прочитать данные: $e'
            : 'Could not parse schedule: $e';
      });
    }
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text ?? '';
    if (text.trim().isEmpty) return;
    _inputController.text = text.trim();
    _parseContent(text);
  }

  Future<void> _pickFile() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      String content;
      if (file.bytes != null) {
        content = utf8.decode(file.bytes!, allowMalformed: true);
      } else if (file.path != null) {
        content = await File(file.path!).readAsString();
      } else {
        return;
      }
      if (!mounted) return;
      _parseContent(content, fileName: file.name);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
      });
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _confirmAdd(SmenaStore store) {
    final parsed = _parsed;
    if (parsed == null) return;
    final l10n = store.l10n;
    final name = _nameController.text.trim().isEmpty
        ? (l10n.isRu ? 'Коллега' : 'Colleague')
        : _nameController.text.trim();
    store.addSharedSchedule(
      parsed.copyWith(
        id: '',
        ownerName: name,
        avatarColorValue: _avatarColorValue,
        isVisible: true,
        importedAt: DateTime.now().toUtc(),
      ),
    );
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          l10n.isRu
              ? 'График «$name» добавлен (${parsed.entries.length})'
              : 'Added "$name" (${parsed.entries.length} entries)',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    String? dateSpan;
    if (_parsed != null && _parsed!.entries.isNotEmpty) {
      final keys = _parsed!.entries.map((e) => e.dateKey).toList()..sort();
      dateSpan = '${l10n.formatShortDate(keys.first)} – ${l10n.formatShortDate(keys.last)}';
    }

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: colors.glassBorder, width: 0.5),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: colors.textMuted.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.importSchedule,
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: colors.textSecondary),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 6, 20, 24 + bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // File picker CTA
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: _picking ? null : _pickFile,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.textPrimary,
                        backgroundColor: colors.surfaceElevated,
                        side: BorderSide(color: colors.glassBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      icon: _picking
                          ? SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colors.accentBlue,
                              ),
                            )
                          : Icon(
                              Icons.folder_open_rounded,
                              color: colors.accentBlue,
                              size: 20,
                            ),
                      label: Text(
                        l10n.isRu
                            ? 'Выбрать файл (.smena-invite, .json, .ics)'
                            : 'Pick file (.smena-invite, .json, .ics)',
                        style: const TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          l10n.isRu
                              ? 'Или вставьте код / JSON'
                              : 'Or paste invite code / JSON',
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: _pasteFromClipboard,
                        icon: Icon(
                          Icons.content_paste_rounded,
                          size: 16,
                          color: colors.accentBlue,
                        ),
                        label: Text(
                          l10n.isRu ? 'Вставить' : 'Paste',
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: colors.accentBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  TextField(
                    controller: _inputController,
                    maxLines: 3,
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 13,
                      color: colors.textPrimary,
                    ),
                    decoration: const InputDecoration(
                      hintText: 'SMENA1:...  /  { ... }  /  BEGIN:VCALENDAR...',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton(
                      onPressed: () => _parseContent(_inputController.text),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.surfaceElevated,
                        foregroundColor: colors.textPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: colors.glassBorder),
                        ),
                      ),
                      child: Text(
                        l10n.isRu ? 'Проверить' : 'Parse',
                        style: const TextStyle(
                          fontFamily: smenaFontFamily,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.shiftDayRed.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: colors.shiftDayRed.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            color: colors.shiftDayRed,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _error!,
                              style: TextStyle(
                                fontFamily: smenaFontFamily,
                                fontSize: 12.5,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (_parsed != null) ...[
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: colors.surfaceElevated,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Color(_avatarColorValue).withValues(alpha: 0.6),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 20,
                                backgroundColor: Color(_avatarColorValue),
                                child: Text(
                                  (_nameController.text.trim().isNotEmpty
                                          ? _nameController.text.trim()[0]
                                          : '?')
                                      .toUpperCase(),
                                  style: const TextStyle(
                                    fontFamily: smenaFontFamily,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.isRu
                                          ? 'Найдено записей: ${_parsed!.entries.length}'
                                          : 'Entries found: ${_parsed!.entries.length}',
                                      style: TextStyle(
                                        fontFamily: smenaFontFamily,
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                    if (dateSpan != null)
                                      Text(
                                        dateSpan,
                                        style: TextStyle(
                                          fontFamily: smenaFontFamily,
                                          fontSize: 12,
                                          color: colors.textSecondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const Icon(
                                Icons.check_circle_rounded,
                                color: Color(0xFF34C759),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _nameController,
                            onChanged: (_) => setState(() {}),
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              color: colors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              fillColor: colors.surfaceCard,
                              labelText: l10n.ownerName,
                            ),
                          ),
                          const SizedBox(height: 12),
                          SizedBox(
                            height: 32,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: smenaPaletteColors.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 7),
                              itemBuilder: (context, idx) {
                                final c = smenaPaletteColors[idx];
                                final v = c.toARGB32();
                                final selected = v == _avatarColorValue;
                                return GestureDetector(
                                  onTap: () =>
                                      setState(() => _avatarColorValue = v),
                                  child: Container(
                                    width: 30,
                                    height: 30,
                                    decoration: BoxDecoration(
                                      color: c,
                                      shape: BoxShape.circle,
                                      border: selected
                                          ? Border.all(
                                              color: colors.textPrimary,
                                              width: 2.2,
                                            )
                                          : null,
                                    ),
                                    child: selected
                                        ? const Icon(
                                            Icons.check_rounded,
                                            size: 14,
                                            color: Colors.white,
                                          )
                                        : null,
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        onPressed: () => _confirmAdd(store),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2F7CF6),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26),
                          ),
                        ),
                        child: Text(
                          l10n.isRu ? 'Добавить график' : 'Add schedule',
                          style: const TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
