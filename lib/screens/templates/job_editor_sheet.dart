import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/smena_l10n.dart';
import '../../models/models.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

class JobEditorSheet extends StatefulWidget {
  const JobEditorSheet({super.key, this.job});

  final Job? job;

  static Future<Job?> show(BuildContext context, {Job? job}) {
    return showModalBottomSheet<Job>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => JobEditorSheet(job: job),
    );
  }

  @override
  State<JobEditorSheet> createState() => _JobEditorSheetState();
}

class _JobEditorSheetState extends State<JobEditorSheet> {
  static const List<String> _currencies = [
    'RUB',
    'USD',
    'EUR',
    'UAH',
    'BYN',
    'KZT',
    'GBP',
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _rateCtrl;
  late int _colorValue;
  late String _currencyCode;
  late bool _isVisible;

  bool get _isEditing => widget.job != null;

  @override
  void initState() {
    super.initState();
    final store = context.read<SmenaStore>();
    final job = widget.job;
    _nameCtrl = TextEditingController(text: job?.name ?? '');
    _rateCtrl = TextEditingController(
      text: job != null && job.defaultHourlyRate > 0
          ? _formatNum(job.defaultHourlyRate)
          : '',
    );
    _colorValue = job?.colorValue ?? smenaPaletteColors[3].toARGB32();
    _currencyCode = job?.currencyCode ?? store.settings.currencyCode;
    _isVisible = job?.isVisible ?? true;
    _nameCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _rateCtrl.dispose();
    super.dispose();
  }

  String _formatNum(double value) {
    if ((value - value.roundToDouble()).abs() < 0.001) {
      return value.round().toString();
    }
    return value.toString();
  }

  void _save(SmenaStore store) {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    final rate =
        double.tryParse(_rateCtrl.text.trim().replaceAll(',', '.')) ?? 0.0;
    final job = Job(
      id: widget.job?.id ?? '',
      name: name,
      colorValue: _colorValue,
      currencyCode: _currencyCode,
      defaultHourlyRate: rate < 0 ? 0.0 : rate,
      isVisible: _isVisible,
      sortOrder: widget.job?.sortOrder ?? store.jobs.length,
    );
    final saved = _isEditing
        ? (() {
            store.updateJob(job);
            return job;
          })()
        : store.addJob(job);
    Navigator.of(context).pop(saved);
  }

  Future<void> _confirmDelete(
    SmenaStore store,
    SmenaL10n l10n,
    SmenaColors colors,
  ) async {
    final job = widget.job;
    if (job == null || store.jobs.length <= 1) return;
    final tplCount = store.templates.where((t) => t.jobId == job.id).length;
    final entryCount = store.shiftEntries.where((e) => e.jobId == job.id).length;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surfaceCard,
        title: Text(
          l10n.isRu ? 'Удалить работу?' : 'Delete job?',
          style: TextStyle(
            fontFamily: smenaFontFamily,
            color: colors.textPrimary,
          ),
        ),
        content: Text(
          tplCount > 0 || entryCount > 0
              ? (l10n.isRu
                  ? 'Будут удалены работа «${job.name}», $tplCount шаблонов и $entryCount смен.'
                  : 'This will remove "${job.name}", $tplCount templates, and $entryCount shifts.')
              : (l10n.isRu
                  ? 'Работа «${job.name}» будет удалена.'
                  : 'Job "${job.name}" will be deleted.'),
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
      store.deleteJob(job.id);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final colors = SmenaColors.of(context);
    final l10n = store.l10n;
    final canSave = _nameCtrl.text.trim().isNotEmpty;
    final canDelete = _isEditing && store.jobs.length > 1;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final screenH = MediaQuery.sizeOf(context).height;

    return Container(
      constraints: BoxConstraints(maxHeight: screenH * 0.9),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(
          top: BorderSide(color: colors.glassBorder, width: 0.6),
        ),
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
                    _isEditing ? l10n.editJob : l10n.addJob,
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
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 6, 16, 28 + bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: colors.surfaceCard,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: colors.glassBorder, width: 0.5),
                    ),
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
                            labelText: l10n.jobName,
                            hintText: l10n.defaultJobName,
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _rateCtrl,
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            color: colors.textPrimary,
                          ),
                          decoration: InputDecoration(
                            labelText: l10n.hourlyRate,
                            suffixText: currencySymbol(_currencyCode),
                            hintText: '0',
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.isRu
                                    ? 'Показывать в календаре'
                                    : 'Visible in calendar',
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 16,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            Switch(
                              value: _isVisible,
                              onChanged: (v) => setState(() => _isVisible = v),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: colors.surfaceCard,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: colors.glassBorder, width: 0.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.currency,
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final code in _currencies)
                              GestureDetector(
                                onTap: () =>
                                    setState(() => _currencyCode = code),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 140),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 13,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: code == _currencyCode
                                        ? colors.todayFill
                                        : colors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    '$code ${currencySymbol(code)}',
                                    style: TextStyle(
                                      fontFamily: smenaFontFamily,
                                      fontSize: 13.5,
                                      fontWeight: code == _currencyCode
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: code == _currencyCode
                                          ? colors.todayText
                                          : colors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          l10n.color,
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (final c in smenaPaletteColors)
                              GestureDetector(
                                onTap: () =>
                                    setState(() => _colorValue = c.toARGB32()),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 140),
                                  width: 34,
                                  height: 34,
                                  decoration: BoxDecoration(
                                    color: c,
                                    shape: BoxShape.circle,
                                    border: c.toARGB32() == _colorValue
                                        ? Border.all(
                                            color: Colors.white,
                                            width: 2.5,
                                          )
                                        : null,
                                  ),
                                  child: c.toARGB32() == _colorValue
                                      ? Icon(
                                          Icons.check_rounded,
                                          size: 18,
                                          color: c.computeLuminance() > 0.65
                                              ? Colors.black
                                              : Colors.white,
                                        )
                                      : null,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (_isEditing) ...[
                    const SizedBox(height: 18),
                    OutlinedButton.icon(
                      onPressed: canDelete
                          ? () => _confirmDelete(store, l10n, colors)
                          : null,
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        color: canDelete ? colors.shiftDayRed : colors.textMuted,
                      ),
                      label: Text(
                        canDelete
                            ? l10n.delete
                            : (l10n.isRu
                                ? 'Нельзя удалить единственную работу'
                                : 'Cannot delete the only job'),
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          color: canDelete
                              ? colors.shiftDayRed
                              : colors.textMuted,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: canDelete
                              ? colors.shiftDayRed.withValues(alpha: 0.45)
                              : colors.divider,
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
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
