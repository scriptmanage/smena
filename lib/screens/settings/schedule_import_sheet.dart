import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/smena_l10n.dart';
import '../../services/schedule_import_service.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

Future<void> showScheduleImportSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const ScheduleImportSheet(),
  );
}

class ScheduleImportSheet extends StatefulWidget {
  const ScheduleImportSheet({super.key});

  @override
  State<ScheduleImportSheet> createState() => _ScheduleImportSheetState();
}

class _ScheduleImportSheetState extends State<ScheduleImportSheet> {
  final TextEditingController _textController = TextEditingController();

  bool _showTextEditor = false;
  bool _busy = false;
  String? _error;
  ScheduleImportPreview? _preview;
  ImportConflictMode _mode = ImportConflictMode.replaceRange;

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  void _haptic(SmenaStore store) {
    if (store.settings.hapticsAndClicksEnabled) {
      HapticFeedback.lightImpact();
    }
  }

  Future<void> _copyAiPrompt(SmenaStore store) async {
    _haptic(store);
    final l10n = store.l10n;
    final prompt = ScheduleImportService.aiPromptTemplate(
      store.settings.localeCode,
    );
    await Clipboard.setData(ClipboardData(text: prompt));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          l10n.isRu
              ? 'Промпт скопирован! Вставьте его в ChatGPT / Claude / Gemini.'
              : 'Prompt copied! Paste it into ChatGPT / Claude / Gemini.',
        ),
      ),
    );
  }

  Future<void> _pickFile(SmenaStore store) async {
    _haptic(store);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: true,
      );
      if (result == null || result.files.isEmpty) {
        if (mounted) setState(() => _busy = false);
        return;
      }
      final file = result.files.first;
      String content;
      if (file.bytes != null) {
        content = utf8.decode(file.bytes!, allowMalformed: true);
      } else if (file.path != null) {
        content = await File(file.path!).readAsString();
      } else {
        if (mounted) setState(() => _busy = false);
        return;
      }

      _parsePreview(store, content, fileName: file.name);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _preview = null;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pasteFromClipboard(SmenaStore store) async {
    _haptic(store);
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      if (!mounted) return;
      setState(() {
        _showTextEditor = true;
        _error = store.l10n.isRu
            ? 'Буфер обмена пуст — вставьте JSON или CSV вручную'
            : 'Clipboard is empty — paste JSON or CSV manually';
      });
      return;
    }
    _textController.text = text;
    _showTextEditor = true;
    _parsePreview(store, text);
  }

  void _parsePreview(SmenaStore store, String content, {String? fileName}) {
    try {
      final preview = ScheduleImportService.previewImport(
        content,
        store,
        fileName: fileName,
      );
      setState(() {
        _preview = preview;
        _error = null;
      });
    } catch (e) {
      setState(() {
        _preview = null;
        _error = e.toString();
      });
    }
  }

  Future<void> _applyImport(SmenaStore store) async {
    final preview = _preview;
    if (preview == null) return;
    _haptic(store);
    setState(() => _busy = true);
    final l10n = store.l10n;
    try {
      final res = await ScheduleImportService.applyImport(
        preview,
        store,
        mode: _mode,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      final msg = l10n.isRu
          ? 'Создано шаблонов: ${res.createdTemplates}, добавлено смен: ${res.importedShifts}, графиков друзей: ${res.importedSharedSchedules}'
          : 'Templates created: ${res.createdTemplates}, shifts added: ${res.importedShifts}, shared schedules: ${res.importedSharedSchedules}';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString());
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _formatBadge(ScheduleImportFormat format, SmenaL10n l10n) =>
      switch (format) {
        ScheduleImportFormat.smenaScheduleJson => 'SMENA JSON',
        ScheduleImportFormat.csv => 'CSV',
        ScheduleImportFormat.ics => 'ICS',
        ScheduleImportFormat.fullBackup =>
          l10n.isRu ? 'БЭКАП (.SMENA)' : 'BACKUP (.SMENA)',
      };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final bottomPad = MediaQuery.viewInsetsOf(context).bottom +
        MediaQuery.paddingOf(context).bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: colors.glassBorder, width: 0.6)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: colors.textMuted.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.isRu
                        ? 'Импорт графика (1–3 года / AI)'
                        : 'Bulk Schedule Import (AI)',
                    style: Theme.of(context).textTheme.titleLarge,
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
              padding: EdgeInsets.fromLTRB(20, 8, 20, bottomPad + 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // AI Prompt card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          colors.accentBlue.withValues(alpha: 0.22),
                          colors.shiftNightBlue.withValues(alpha: 0.14),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: colors.accentBlue.withValues(alpha: 0.35),
                        width: 0.7,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 20,
                              color: colors.accentBlue,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.isRu
                                    ? 'Быстрое заполнение через ИИ'
                                    : 'Fast setup with AI',
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.isRu
                              ? 'Скопируйте промпт → отправьте в ChatGPT / Claude / Gemini со своим графиком → вставьте готовый JSON сюда.'
                              : 'Copy the prompt → send to ChatGPT / Claude / Gemini with your schedule → paste the generated JSON here.',
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 12.5,
                            height: 1.38,
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor:
                                colors.accentBlue.withValues(alpha: 0.22),
                            foregroundColor: colors.textPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => _copyAiPrompt(store),
                          icon: const Icon(Icons.copy_rounded, size: 17),
                          label: Text(
                            l10n.isRu
                                ? 'Скопировать промпт для нейронки'
                                : 'Copy AI prompt template',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Source buttons
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.surfaceElevated,
                      foregroundColor: colors.textPrimary,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: colors.glassBorder, width: 0.6),
                      ),
                    ),
                    onPressed: _busy ? null : () => _pickFile(store),
                    icon: const Icon(Icons.folder_open_rounded, size: 20),
                    label: Text(
                      l10n.isRu
                          ? 'Выбрать файл (.json / .csv / .ics / .smena)'
                          : 'Choose file (.json / .csv / .ics / .smena)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44),
                            side: BorderSide(color: colors.glassBorder),
                            foregroundColor: colors.textPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed:
                              _busy ? null : () => _pasteFromClipboard(store),
                          icon: const Icon(
                            Icons.content_paste_rounded,
                            size: 18,
                          ),
                          label: Text(
                            l10n.isRu
                                ? 'Вставить текст из буфера'
                                : 'Paste from clipboard',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.outlined(
                        style: IconButton.styleFrom(
                          minimumSize: const Size(44, 44),
                          side: BorderSide(color: colors.glassBorder),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        tooltip: l10n.isRu ? 'Поле ввода' : 'Text editor',
                        onPressed: () => setState(
                          () => _showTextEditor = !_showTextEditor,
                        ),
                        icon: Icon(
                          _showTextEditor
                              ? Icons.expand_less_rounded
                              : Icons.edit_note_rounded,
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),

                  // Expandable raw text editor
                  if (_showTextEditor) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _textController,
                      maxLines: 7,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 12.5,
                        color: colors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: l10n.isRu
                            ? 'Вставьте JSON (smena-schedule-v1) или CSV...'
                            : 'Paste JSON (smena-schedule-v1) or CSV...',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton.tonalIcon(
                        onPressed: () {
                          _haptic(store);
                          _parsePreview(store, _textController.text);
                        },
                        icon: const Icon(Icons.fact_check_rounded, size: 18),
                        label: Text(l10n.isRu ? 'Проверить' : 'Validate'),
                      ),
                    ),
                  ],

                  // Parse error
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: colors.shiftDayRed.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: colors.shiftDayRed.withValues(alpha: 0.35),
                          width: 0.7,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 18,
                            color: colors.shiftDayRed,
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

                  // Live preview card
                  if (_preview != null) ...[
                    const SizedBox(height: 16),
                    _PreviewCard(
                      preview: _preview!,
                      badgeLabel: _formatBadge(_preview!.format, l10n),
                      l10n: l10n,
                      colors: colors,
                    ),
                    const SizedBox(height: 14),

                    // Conflict mode segmented pills
                    if (_preview!.format != ScheduleImportFormat.fullBackup) ...[
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 8),
                        child: Text(
                          l10n.isRu ? 'Режим импорта' : 'Import mode',
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: colors.surfaceElevated.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(14),
                          border:
                              Border.all(color: colors.glassBorder, width: 0.5),
                        ),
                        child: Row(
                          children: [
                            (
                              ImportConflictMode.replaceRange,
                              l10n.isRu ? 'Заменить период' : 'Replace range',
                            ),
                            (
                              ImportConflictMode.merge,
                              l10n.isRu ? 'Добавить' : 'Merge',
                            ),
                            (
                              ImportConflictMode.replaceAll,
                              l10n.isRu ? 'Заменить всё' : 'Replace all',
                            ),
                          ].map((opt) {
                            final selected = opt.$1 == _mode;
                            return Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => setState(() => _mode = opt.$1),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 9),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? colors.accentBlue
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    opt.$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: smenaFontFamily,
                                      fontSize: 11.5,
                                      fontWeight: selected
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: selected
                                          ? Colors.white
                                          : colors.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accentBlue,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(25),
                        ),
                      ),
                      onPressed: _busy || !_preview!.hasContent
                          ? null
                          : () => _applyImport(store),
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.download_done_rounded, size: 20),
                      label: Text(
                        l10n.isRu ? 'Импортировать график' : 'Import schedule',
                        style: const TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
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

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({
    required this.preview,
    required this.badgeLabel,
    required this.l10n,
    required this.colors,
  });

  final ScheduleImportPreview preview;
  final String badgeLabel;
  final SmenaL10n l10n;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    final rangeLabel = (preview.startKey != null && preview.endKey != null)
        ? '${preview.startKey} — ${preview.endKey}'
        : '—';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceElevated.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.glassBorder, width: 0.6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.accentBlue.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badgeLabel,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: colors.accentBlue,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  preview.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _PreviewStatRow(
            label: l10n.isRu ? 'Период' : 'Date span',
            value: rangeLabel,
            colors: colors,
          ),
          const SizedBox(height: 4),
          _PreviewStatRow(
            label: l10n.isRu ? 'Смен' : 'Shifts',
            value: '${preview.shiftCount}',
            colors: colors,
          ),
          if (preview.sharedSchedules.isNotEmpty) ...[
            const SizedBox(height: 4),
            _PreviewStatRow(
              label: l10n.isRu ? 'Графики друзей' : 'Shared schedules',
              value:
                  '${preview.sharedSchedules.length} (${preview.sharedEntryCount})',
              colors: colors,
            ),
          ],
          if (preview.jobName != null && preview.jobName!.isNotEmpty) ...[
            const SizedBox(height: 4),
            _PreviewStatRow(
              label: l10n.isRu ? 'Работа' : 'Job',
              value: preview.jobName!,
              colors: colors,
            ),
          ],
          if (preview.newTemplateNames.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              l10n.isRu ? 'Новые шаблоны:' : 'New templates:',
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: colors.shiftVacationAmber,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: preview.newTemplateNames.map((name) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.shiftVacationAmber.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: colors.shiftVacationAmber.withValues(alpha: 0.4),
                      width: 0.6,
                    ),
                  ),
                  child: Text(
                    '+ $name',
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: colors.shiftVacationAmber,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
          if (preview.warnings.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.shiftVacationAmber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.isRu
                        ? 'Предупреждения (${preview.warnings.length})'
                        : 'Warnings (${preview.warnings.length})',
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: colors.shiftVacationAmber,
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...preview.warnings.take(3).map(
                        (w) => Text(
                          '• $w',
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 11.5,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PreviewStatRow extends StatelessWidget {
  const _PreviewStatRow({
    required this.label,
    required this.value,
    required this.colors,
  });

  final String label;
  final String value;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontFamily: smenaFontFamily,
            fontSize: 13,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontFamily: smenaFontFamily,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
