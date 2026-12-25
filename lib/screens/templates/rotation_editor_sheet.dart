import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/smena_l10n.dart';
import '../../models/models.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';
import 'apply_rotation_sheet.dart';

class RotationEditorSheet extends StatefulWidget {
  const RotationEditorSheet({super.key, this.rotation});

  final RotationPattern? rotation;

  static Future<RotationPattern?> show(
    BuildContext context, {
    RotationPattern? rotation,
  }) {
    return showModalBottomSheet<RotationPattern>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => RotationEditorSheet(rotation: rotation),
    );
  }

  @override
  State<RotationEditorSheet> createState() => _RotationEditorSheetState();
}

class _RotationEditorSheetState extends State<RotationEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _descCtrl;
  late String _jobId;
  late List<String?> _steps;

  bool get _isEditing => widget.rotation != null;

  @override
  void initState() {
    super.initState();
    final store = context.read<SmenaStore>();
    final rot = widget.rotation;
    _nameCtrl = TextEditingController(text: rot?.name ?? '');
    _descCtrl = TextEditingController(text: rot?.description ?? '');
    _jobId = rot?.jobId ?? (store.jobs.isNotEmpty ? store.jobs.first.id : '');
    _steps = rot != null ? List<String?>.from(rot.steps) : <String?>[];
    _nameCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _save(SmenaStore store) {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty || _steps.isEmpty) return;

    final rot = RotationPattern(
      id: widget.rotation?.id ?? '',
      name: name,
      jobId: _jobId,
      steps: List<String?>.from(_steps),
      isPreset: widget.rotation?.isPreset ?? false,
      description: _descCtrl.text.trim(),
    );

    final saved = _isEditing
        ? (() {
            store.updateRotation(rot);
            return rot;
          })()
        : store.addRotation(rot);
    Navigator.of(context).pop(saved);
  }

  void _moveStep(int index, int delta) {
    final target = index + delta;
    if (target < 0 || target >= _steps.length) return;
    setState(() {
      final item = _steps.removeAt(index);
      _steps.insert(target, item);
    });
  }

  Future<void> _confirmDelete(
    SmenaStore store,
    SmenaL10n l10n,
    SmenaColors colors,
  ) async {
    final rot = widget.rotation;
    if (rot == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surfaceCard,
        title: Text(
          l10n.isRu ? 'Удалить чередование?' : 'Delete rotation?',
          style: TextStyle(
            fontFamily: smenaFontFamily,
            color: colors.textPrimary,
          ),
        ),
        content: Text(
          l10n.isRu
              ? 'Чередование «${rot.name}» будет удалено.'
              : 'Rotation "${rot.name}" will be deleted.',
          style: TextStyle(
            fontFamily: smenaFontFamily,
            color: colors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: colors.shiftDayRed,
              foregroundColor: Colors.white,
            ),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      store.deleteRotation(rot.id);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final colors = SmenaColors.of(context);
    final l10n = store.l10n;
    final canSave = _nameCtrl.text.trim().isNotEmpty && _steps.isNotEmpty;
    final screenH = MediaQuery.sizeOf(context).height;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    final jobTemplates = store.activeTemplates
        .where((t) => t.jobId == _jobId)
        .toList(growable: false);
    final paletteTemplates =
        jobTemplates.isNotEmpty ? jobTemplates : store.activeTemplates;

    return Container(
      constraints: BoxConstraints(maxHeight: screenH * 0.94),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: colors.glassBorder, width: 0.6),
        ),
      ),
      child: Column(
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Row(
              children: [
                Material(
                  color: colors.surfaceElevated,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    customBorder: const CircleBorder(),
                    child: SizedBox(
                      width: 36,
                      height: 36,
                      child: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _isEditing ? l10n.editRotation : l10n.addRotation,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                FilledButton(
                  onPressed: canSave ? () => _save(store) : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accentBlue,
                    disabledBackgroundColor: colors.surfaceElevated,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                  child: Text(
                    l10n.save,
                    style: const TextStyle(
                      fontFamily: smenaFontFamily,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(16, 6, 16, 28 + bottomInset),
              children: [
                _card(
                  colors,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _nameCtrl,
                        textCapitalization: TextCapitalization.sentences,
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          color: colors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          labelText: l10n.rotationName,
                          hintText: l10n.isRu ? 'Например: 3/3' : 'e.g. 3/3',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _descCtrl,
                        textCapitalization: TextCapitalization.sentences,
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          color: colors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          labelText: l10n.isRu ? 'Описание' : 'Description',
                          hintText: l10n.isRu
                              ? 'Необязательная заметка'
                              : 'Optional note',
                        ),
                      ),
                      if (store.jobs.length > 1) ...[
                        const SizedBox(height: 14),
                        Text(
                          l10n.segmentJobs,
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final job in store.jobs)
                              GestureDetector(
                                onTap: () => setState(() => _jobId = job.id),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: job.id == _jobId
                                        ? colors.todayFill
                                        : colors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: Color(job.colorValue),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        job.name,
                                        style: TextStyle(
                                          fontFamily: smenaFontFamily,
                                          fontSize: 13,
                                          fontWeight: job.id == _jobId
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: job.id == _jobId
                                              ? colors.todayText
                                              : colors.textPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Step-by-step sequence builder
                _card(
                  colors,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${l10n.isRu ? 'Дни цикла' : 'Cycle steps'} (${_steps.length})',
                              style: TextStyle(
                                fontFamily: smenaFontFamily,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: colors.textSecondary,
                              ),
                            ),
                          ),
                          if (_steps.isNotEmpty)
                            TextButton(
                              onPressed: () => setState(() => _steps.clear()),
                              child: Text(
                                l10n.isRu ? 'Очистить' : 'Clear',
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  color: colors.shiftDayRed,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_steps.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 18,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            l10n.isRu
                                ? 'Нажимайте на смены или «Выходной» ниже, чтобы собрать цикл'
                                : 'Tap shifts or "Rest" below to build the cycle',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 13.5,
                              color: colors.textMuted,
                            ),
                          ),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (var i = 0; i < _steps.length; i++)
                              _StepChip(
                                index: i,
                                template: _steps[i] != null
                                    ? store.templateById(_steps[i]!)
                                    : null,
                                colors: colors,
                                l10n: l10n,
                                onRemove: () =>
                                    setState(() => _steps.removeAt(i)),
                                onMoveLeft: i > 0
                                    ? () => _moveStep(i, -1)
                                    : null,
                                onMoveRight: i < _steps.length - 1
                                    ? () => _moveStep(i, 1)
                                    : null,
                              ),
                          ],
                        ),
                      const SizedBox(height: 16),
                      Text(
                        l10n.isRu ? 'Добавить день' : 'Add day',
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final tpl in paletteTemplates)
                            GestureDetector(
                              onTap: () => setState(() => _steps.add(tpl.id)),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: Color(tpl.colorValue),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      SmenaIcons.iconFor(tpl.iconKey),
                                      size: 16,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      tpl.shortLabel,
                                      style: const TextStyle(
                                        fontFamily: smenaFontFamily,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          GestureDetector(
                            onTap: () => setState(() => _steps.add(null)),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surfaceElevated,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: colors.divider),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.add_rounded,
                                    size: 16,
                                    color: colors.textPrimary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    l10n.restDay,
                                    style: TextStyle(
                                      fontFamily: smenaFontFamily,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Live 14-day preview bar
                if (_steps.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _card(
                    colors,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.isRu
                              ? 'Предпросмотр на 14 дней'
                              : '14-day preview',
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            for (var d = 0; d < 14; d++) ...[
                              Expanded(
                                child: _PreviewBarCell(
                                  dayIndex: d + 1,
                                  template: _steps[d % _steps.length] != null
                                      ? store.templateById(
                                          _steps[d % _steps.length]!,
                                        )
                                      : null,
                                  colors: colors,
                                ),
                              ),
                              if (d < 13) const SizedBox(width: 3),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                if (_isEditing) ...[
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _steps.isEmpty
                              ? null
                              : () {
                                  final current = widget.rotation!.copyWith(
                                    name: _nameCtrl.text.trim().isEmpty
                                        ? widget.rotation!.name
                                        : _nameCtrl.text.trim(),
                                    steps: List<String?>.from(_steps),
                                    jobId: _jobId,
                                    description: _descCtrl.text.trim(),
                                  );
                                  Navigator.of(context).pop();
                                  ApplyRotationSheet.show(
                                    context,
                                    rotation: current,
                                  );
                                },
                          icon: const Icon(Icons.event_repeat_rounded, size: 18),
                          label: Text(l10n.apply),
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.accentBlue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        onPressed: () => _confirmDelete(store, l10n, colors),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: colors.shiftDayRed,
                        ),
                        label: Text(
                          l10n.delete,
                          style: TextStyle(color: colors.shiftDayRed),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color: colors.shiftDayRed.withValues(alpha: 0.45),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 13,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(SmenaColors colors, {required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.glassBorder, width: 0.5),
      ),
      child: child,
    );
  }
}

class _StepChip extends StatelessWidget {
  const _StepChip({
    required this.index,
    required this.template,
    required this.colors,
    required this.l10n,
    required this.onRemove,
    this.onMoveLeft,
    this.onMoveRight,
  });

  final int index;
  final ShiftTemplate? template;
  final SmenaColors colors;
  final SmenaL10n l10n;
  final VoidCallback onRemove;
  final VoidCallback? onMoveLeft;
  final VoidCallback? onMoveRight;

  @override
  Widget build(BuildContext context) {
    final isRest = template == null;
    final bg = isRest ? colors.surfaceElevated : Color(template!.colorValue);
    final fg = isRest
        ? colors.textPrimary
        : (bg.computeLuminance() > 0.62 ? Colors.black : Colors.white);

    return GestureDetector(
      onTap: onRemove,
      onLongPress: () => _showReorderMenu(context),
      child: Container(
        padding: const EdgeInsets.fromLTRB(9, 6, 7, 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: isRest ? Border.all(color: colors.divider, width: 0.8) : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '${l10n.isRu ? 'Д' : 'D'}${index + 1}',
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: fg.withValues(alpha: 0.78),
              ),
            ),
            const SizedBox(width: 5),
            Text(
              isRest ? l10n.restDay : template!.shortLabel,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
            const SizedBox(width: 4),
            Icon(
              Icons.close_rounded,
              size: 14,
              color: fg.withValues(alpha: 0.75),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showReorderMenu(BuildContext context) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: colors.surfaceCard,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onMoveLeft != null)
              ListTile(
                leading: const Icon(Icons.arrow_back_rounded),
                title: Text(l10n.isRu ? 'Сдвинуть влево' : 'Move left'),
                onTap: () => Navigator.of(ctx).pop('left'),
              ),
            if (onMoveRight != null)
              ListTile(
                leading: const Icon(Icons.arrow_forward_rounded),
                title: Text(l10n.isRu ? 'Сдвинуть вправо' : 'Move right'),
                onTap: () => Navigator.of(ctx).pop('right'),
              ),
            ListTile(
              leading: Icon(Icons.delete_outline_rounded, color: colors.shiftDayRed),
              title: Text(
                l10n.delete,
                style: TextStyle(color: colors.shiftDayRed),
              ),
              onTap: () => Navigator.of(ctx).pop('delete'),
            ),
          ],
        ),
      ),
    );
    switch (action) {
      case 'left':
        onMoveLeft?.call();
      case 'right':
        onMoveRight?.call();
      case 'delete':
        onRemove();
    }
  }
}

class _PreviewBarCell extends StatelessWidget {
  const _PreviewBarCell({
    required this.dayIndex,
    required this.template,
    required this.colors,
  });

  final int dayIndex;
  final ShiftTemplate? template;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    final isRest = template == null;
    final bg = isRest ? colors.surfaceElevated : Color(template!.colorValue);
    return Column(
      children: [
        Container(
          height: 22,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(5),
            border: isRest ? Border.all(color: colors.divider, width: 0.5) : null,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          '$dayIndex',
          style: TextStyle(
            fontFamily: smenaFontFamily,
            fontSize: 9.5,
            color: colors.textMuted,
          ),
        ),
      ],
    );
  }
}
