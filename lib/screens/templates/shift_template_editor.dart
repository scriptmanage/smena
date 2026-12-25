import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/smena_l10n.dart';
import '../../models/models.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

class ShiftTemplateEditor extends StatefulWidget {
  const ShiftTemplateEditor({
    super.key,
    this.template,
    this.initialJobId,
  });

  final ShiftTemplate? template;
  final String? initialJobId;

  static Future<ShiftTemplate?> show(
    BuildContext context, {
    ShiftTemplate? template,
    String? initialJobId,
  }) {
    return showModalBottomSheet<ShiftTemplate>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ShiftTemplateEditor(
        template: template,
        initialJobId: initialJobId,
      ),
    );
  }

  @override
  State<ShiftTemplateEditor> createState() => _ShiftTemplateEditorState();
}

class _ShiftTemplateEditorState extends State<ShiftTemplateEditor> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _shortLabelCtrl;
  late final TextEditingController _hourlyRateCtrl;
  late final TextEditingController _fixedPayCtrl;
  late final TextEditingController _overtimeMultCtrl;
  late final TextEditingController _bonusCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _locationCtrl;

  late String _jobId;
  late int _colorValue;
  late String _iconKey;
  late bool _isAllDay;
  late int _startMinutes;
  late int _endMinutes;
  late int _unpaidBreakMinutes;
  late PayType _payType;
  int? _alarmOffsetMinutes;
  bool _shortLabelEditedManually = false;

  bool get _isEditing => widget.template != null;

  static const List<int?> _alarmPresets = [
    null,
    15,
    30,
    45,
    60,
    90,
    120,
  ];

  static const List<int> _breakPresets = [0, 15, 30, 45, 60, 90];
  static const List<double> _overtimePresets = [1.0, 1.25, 1.5, 2.0];

  @override
  void initState() {
    super.initState();
    final store = context.read<SmenaStore>();
    final tpl = widget.template;
    _jobId = tpl?.jobId ??
        widget.initialJobId ??
        (store.jobs.isNotEmpty ? store.jobs.first.id : '');
    _colorValue = tpl?.colorValue ?? smenaPaletteColors.first.toARGB32();
    _iconKey = tpl?.iconKey ?? 'sun';
    _isAllDay = tpl?.isAllDay ?? false;
    _startMinutes = tpl?.startMinutes ?? 8 * 60;
    _endMinutes = tpl?.endMinutes ?? 20 * 60;
    _unpaidBreakMinutes = tpl?.unpaidBreakMinutes ?? 0;
    _payType = tpl?.payType ?? PayType.hourly;
    _alarmOffsetMinutes = tpl?.alarmOffsetMinutes;

    _nameCtrl = TextEditingController(text: tpl?.name ?? '');
    _shortLabelCtrl = TextEditingController(text: tpl?.shortLabel ?? '');
    _shortLabelEditedManually =
        tpl != null && tpl.shortLabel.isNotEmpty && tpl.shortLabel != tpl.name;
    _hourlyRateCtrl = TextEditingController(
      text: tpl?.hourlyRate != null ? _formatNum(tpl!.hourlyRate!) : '',
    );
    _fixedPayCtrl = TextEditingController(
      text: tpl != null && tpl.fixedPay > 0 ? _formatNum(tpl.fixedPay) : '',
    );
    _overtimeMultCtrl = TextEditingController(
      text: _formatNum(tpl?.overtimeMultiplier ?? 1.5),
    );
    _bonusCtrl = TextEditingController(
      text: tpl != null && tpl.bonusPerShift > 0
          ? _formatNum(tpl.bonusPerShift)
          : '',
    );
    _notesCtrl = TextEditingController(text: tpl?.notes ?? '');
    _locationCtrl = TextEditingController(text: tpl?.location ?? '');

    _nameCtrl.addListener(() {
      if (!_shortLabelEditedManually && _shortLabelCtrl.text != _nameCtrl.text) {
        _shortLabelCtrl.text = _nameCtrl.text;
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _shortLabelCtrl.dispose();
    _hourlyRateCtrl.dispose();
    _fixedPayCtrl.dispose();
    _overtimeMultCtrl.dispose();
    _bonusCtrl.dispose();
    _notesCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  String _formatNum(double value) {
    if ((value - value.roundToDouble()).abs() < 0.001) {
      return value.round().toString();
    }
    return value.toString();
  }

  double? _parseDouble(String raw) {
    final normalized = raw.trim().replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }

  ShiftTemplate _buildPreviewTemplate() {
    final name = _nameCtrl.text.trim();
    final shortLabel = _shortLabelCtrl.text.trim();
    return ShiftTemplate(
      id: widget.template?.id ?? '',
      jobId: _jobId,
      name: name.isEmpty ? '...' : name,
      shortLabel: shortLabel.isEmpty ? (name.isEmpty ? '...' : name) : shortLabel,
      colorValue: _colorValue,
      iconKey: _iconKey,
      isAllDay: _isAllDay,
      startMinutes: _startMinutes,
      endMinutes: _endMinutes,
      unpaidBreakMinutes: _unpaidBreakMinutes,
      payType: _payType,
      hourlyRate: _parseDouble(_hourlyRateCtrl.text),
      fixedPay: _parseDouble(_fixedPayCtrl.text) ?? 0.0,
      overtimeMultiplier: _parseDouble(_overtimeMultCtrl.text) ?? 1.5,
      bonusPerShift: _parseDouble(_bonusCtrl.text) ?? 0.0,
      alarmOffsetMinutes: _alarmOffsetMinutes,
      notes: _notesCtrl.text.trim(),
      location: _locationCtrl.text.trim(),
      sortOrder: widget.template?.sortOrder ?? 0,
      isArchived: widget.template?.isArchived ?? false,
    );
  }

  void _save(SmenaStore store) {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    final shortLabel = _shortLabelCtrl.text.trim();
    final tpl = _buildPreviewTemplate().copyWith(
      name: name,
      shortLabel: shortLabel.isEmpty ? name : shortLabel,
    );
    final saved = _isEditing
        ? (() {
            store.updateTemplate(tpl);
            return tpl;
          })()
        : store.addTemplate(tpl);
    Navigator.of(context).pop(saved);
  }

  Future<void> _pickTime({required bool isStart}) async {
    final current = isStart ? _startMinutes : _endMinutes;
    final initial = TimeOfDay(hour: current ~/ 60, minute: current % 60);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) {
        final store = context.read<SmenaStore>();
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            alwaysUse24HourFormat: store.settings.use24HourFormat,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
    if (picked == null) return;
    setState(() {
      final mins = picked.hour * 60 + picked.minute;
      if (isStart) {
        _startMinutes = mins;
      } else {
        _endMinutes = mins;
      }
    });
  }

  Future<void> _pickCustomColor(SmenaL10n l10n, SmenaColors colors) async {
    final hexCtrl = TextEditingController(
      text: (_colorValue & 0x00FFFFFF)
          .toRadixString(16)
          .padLeft(6, '0')
          .toUpperCase(),
    );
    var preview = Color(_colorValue);
    var r = (preview.r * 255).round();
    var g = (preview.g * 255).round();
    var b = (preview.b * 255).round();

    final result = await showDialog<int>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            void syncHexFromRgb() {
              preview = Color.fromARGB(255, r, g, b);
              hexCtrl.text = (preview.toARGB32() & 0x00FFFFFF)
                  .toRadixString(16)
                  .padLeft(6, '0')
                  .toUpperCase();
            }

            return AlertDialog(
              backgroundColor: colors.surfaceCard,
              title: Text(
                l10n.isRu ? 'Свой цвет' : 'Custom color',
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  color: colors.textPrimary,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 48,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: preview,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '#${hexCtrl.text}',
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontWeight: FontWeight.w700,
                        color: preview.computeLuminance() > 0.5
                            ? Colors.black
                            : Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: hexCtrl,
                    decoration: const InputDecoration(
                      prefixText: '# ',
                      labelText: 'HEX',
                    ),
                    maxLength: 6,
                    onChanged: (v) {
                      if (v.length == 6) {
                        final parsed = int.tryParse('FF$v', radix: 16);
                        if (parsed != null) {
                          setDialogState(() {
                            preview = Color(parsed);
                            r = (preview.r * 255).round();
                            g = (preview.g * 255).round();
                            b = (preview.b * 255).round();
                          });
                        }
                      }
                    },
                  ),
                  _rgbSlider('R', r, const Color(0xFFFF5C72), colors, (v) {
                    setDialogState(() {
                      r = v;
                      syncHexFromRgb();
                    });
                  }),
                  _rgbSlider('G', g, const Color(0xFF34C759), colors, (v) {
                    setDialogState(() {
                      g = v;
                      syncHexFromRgb();
                    });
                  }),
                  _rgbSlider('B', b, const Color(0xFF3E7BFA), colors, (v) {
                    setDialogState(() {
                      b = v;
                      syncHexFromRgb();
                    });
                  }),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(l10n.cancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(preview.toARGB32()),
                  style: FilledButton.styleFrom(
                    backgroundColor: colors.accentBlue,
                    foregroundColor: Colors.white,
                  ),
                  child: Text(l10n.ok),
                ),
              ],
            );
          },
        );
      },
    );
    hexCtrl.dispose();
    if (result != null) {
      setState(() => _colorValue = result);
    }
  }

  Widget _rgbSlider(
    String label,
    int value,
    Color activeColor,
    SmenaColors colors,
    ValueChanged<int> onChanged,
  ) {
    return Row(
      children: [
        SizedBox(
          width: 18,
          child: Text(
            label,
            style: TextStyle(
              fontFamily: smenaFontFamily,
              fontWeight: FontWeight.w600,
              color: colors.textSecondary,
            ),
          ),
        ),
        Expanded(
          child: Slider(
            value: value.toDouble(),
            min: 0,
            max: 255,
            activeColor: activeColor,
            onChanged: (v) => onChanged(v.round()),
          ),
        ),
        SizedBox(
          width: 30,
          child: Text(
            '$value',
            textAlign: TextAlign.end,
            style: TextStyle(
              fontFamily: smenaFontFamily,
              fontSize: 12,
              color: colors.textMuted,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _pickCustomAlarm(SmenaL10n l10n, SmenaColors colors) async {
    final ctrl = TextEditingController(
      text: (_alarmOffsetMinutes ?? 60).toString(),
    );
    final picked = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surfaceCard,
        title: Text(
          l10n.isRu ? 'Напомнить за (минут)' : 'Remind before (minutes)',
          style: TextStyle(
            fontFamily: smenaFontFamily,
            color: colors.textPrimary,
          ),
        ),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(
            suffixText: l10n.minutesShort,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              final mins = int.tryParse(ctrl.text.trim());
              if (mins != null && mins >= 0 && mins <= 1440) {
                Navigator.of(ctx).pop(mins);
              } else {
                Navigator.of(ctx).pop();
              }
            },
            child: Text(l10n.ok),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (picked != null) {
      setState(() => _alarmOffsetMinutes = picked);
    }
  }

  Future<void> _confirmDelete(SmenaStore store, SmenaL10n l10n, SmenaColors colors) async {
    final tpl = widget.template;
    if (tpl == null) return;
    final count = store.shiftEntries.where((e) => e.templateId == tpl.id).length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surfaceCard,
        title: Text(
          l10n.isRu ? 'Удалить шаблон?' : 'Delete template?',
          style: TextStyle(
            fontFamily: smenaFontFamily,
            color: colors.textPrimary,
          ),
        ),
        content: Text(
          count > 0
              ? (l10n.isRu
                  ? 'Этот шаблон используется в $count сменах. Они также будут удалены (можно отменить).'
                  : 'This template is used by $count shifts. They will also be removed (undoable).')
              : (l10n.isRu
                  ? 'Шаблон «${tpl.name}» будет удалён.'
                  : 'Template "${tpl.name}" will be deleted.'),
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
      store.deleteTemplate(tpl.id);
      Navigator.of(context).pop();
    }
  }

  String _formatAlarmLabel(int? mins, SmenaL10n l10n) {
    if (mins == null) return l10n.isRu ? 'Выкл' : 'Off';
    if (mins == 60) return l10n.isRu ? 'За 1ч' : '1h';
    if (mins == 90) return l10n.isRu ? 'За 1.5ч' : '1.5h';
    if (mins == 120) return l10n.isRu ? 'За 2ч' : '2h';
    if (mins % 60 == 0 && mins > 0) {
      final h = mins ~/ 60;
      return l10n.isRu ? 'За $hч' : '${h}h';
    }
    return l10n.isRu ? 'За $minsм' : '${mins}m';
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final colors = SmenaColors.of(context);
    final l10n = store.l10n;
    final use24h = store.settings.use24HourFormat;
    final preview = _buildPreviewTemplate();
    final job = store.jobById(_jobId);
    final jobRate = job?.defaultHourlyRate ?? 0.0;
    final currency = job?.currencyCode ?? store.settings.currencyCode;
    final estPay = preview.estimatedBasePay(jobRate) + preview.bonusPerShift;
    final canSave = _nameCtrl.text.trim().isNotEmpty;
    final screenH = MediaQuery.sizeOf(context).height;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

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
                _CircleCloseButton(
                  colors: colors,
                  onTap: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _isEditing ? l10n.editShift : l10n.addShift,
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
                const SizedBox(width: 8),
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
              padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + bottomInset),
              children: [
                _buildLivePreview(preview, colors, l10n, use24h, currency, estPay),
                const SizedBox(height: 16),

                // Basics card
                _EditorSectionCard(
                  colors: colors,
                  title: l10n.isRu ? 'Основное' : 'General',
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        color: colors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        labelText: l10n.shiftName,
                        hintText: l10n.isRu ? 'Например: День' : 'e.g. Day shift',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _shortLabelCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        color: colors.textPrimary,
                      ),
                      onChanged: (_) {
                        _shortLabelEditedManually = true;
                        setState(() {});
                      },
                      decoration: InputDecoration(
                        labelText: l10n.shortLabel,
                        hintText: l10n.isRu
                            ? 'Текст внутри ячейки календаря'
                            : 'Badge text in calendar cell',
                      ),
                    ),
                    if (store.jobs.length > 1) ...[
                      const SizedBox(height: 14),
                      _fieldLabel(l10n.segmentJobs, colors),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final j in store.jobs)
                            _SelectableChip(
                              label: j.name,
                              leadingColor: Color(j.colorValue),
                              selected: j.id == _jobId,
                              colors: colors,
                              onTap: () => setState(() => _jobId = j.id),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),

                // Color & Icon card
                _EditorSectionCard(
                  colors: colors,
                  title: '${l10n.color} & ${l10n.icon}',
                  children: [
                    _fieldLabel(l10n.color, colors),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final c in smenaPaletteColors)
                          _ColorSwatch(
                            color: c,
                            selected: c.toARGB32() == _colorValue,
                            onTap: () => setState(() => _colorValue = c.toARGB32()),
                          ),
                        GestureDetector(
                          onTap: () => _pickCustomColor(l10n, colors),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: const SweepGradient(
                                colors: [
                                  Color(0xFFFF5C72),
                                  Color(0xFFF4AF37),
                                  Color(0xFF34C759),
                                  Color(0xFF3E7BFA),
                                  Color(0xFFAF52DE),
                                  Color(0xFFFF5C72),
                                ],
                              ),
                              border: !smenaPaletteColors
                                      .any((c) => c.toARGB32() == _colorValue)
                                  ? Border.all(color: Colors.white, width: 2.5)
                                  : null,
                            ),
                            child: const Icon(
                              Icons.colorize_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    _fieldLabel(l10n.icon, colors),
                    const SizedBox(height: 10),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 5,
                        mainAxisSpacing: 8,
                        crossAxisSpacing: 8,
                      ),
                      itemCount: SmenaIcons.keys.length,
                      itemBuilder: (context, index) {
                        final key = SmenaIcons.keys[index];
                        final selected = key == _iconKey;
                        return InkWell(
                          onTap: () => setState(() => _iconKey = key),
                          borderRadius: BorderRadius.circular(14),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            decoration: BoxDecoration(
                              color: selected
                                  ? Color(_colorValue)
                                  : colors.surfaceElevated,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              SmenaIcons.iconFor(key),
                              size: 22,
                              color: selected
                                  ? Colors.white
                                  : colors.textSecondary,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Time card
                _EditorSectionCard(
                  colors: colors,
                  title: l10n.isRu ? 'Время' : 'Schedule',
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.allDay,
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 16,
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                        Switch(
                          value: _isAllDay,
                          onChanged: (v) => setState(() => _isAllDay = v),
                        ),
                      ],
                    ),
                    if (!_isAllDay) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _TimeTile(
                              label: l10n.startTime,
                              value: ShiftTemplate.formatMinutesOfDay(
                                _startMinutes,
                                use24h,
                              ),
                              colors: colors,
                              onTap: () => _pickTime(isStart: true),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _TimeTile(
                              label: l10n.endTime,
                              value: ShiftTemplate.formatMinutesOfDay(
                                _endMinutes,
                                use24h,
                              ),
                              colors: colors,
                              onTap: () => _pickTime(isStart: false),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${l10n.isRu ? 'Всего' : 'Gross'}: '
                                '${l10n.formatDuration(preview.grossMinutes)}'
                                '${_unpaidBreakMinutes > 0 ? ' • ${l10n.isRu ? 'Чистыми' : 'Net'}: ${l10n.formatDuration(preview.netMinutes)}' : ''}',
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            if (preview.isOvernight)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: colors.shiftNightBlue
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  l10n.isRu ? '+1 день' : '+1 day',
                                  style: TextStyle(
                                    fontFamily: smenaFontFamily,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: colors.shiftNightBlue,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _fieldLabel(l10n.unpaidBreak, colors),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final mins in _breakPresets)
                            _SelectableChip(
                              label: mins == 0
                                  ? l10n.none
                                  : '$mins ${l10n.minutesShort}',
                              selected: _unpaidBreakMinutes == mins,
                              colors: colors,
                              onTap: () =>
                                  setState(() => _unpaidBreakMinutes = mins),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),

                // Pay card
                _EditorSectionCard(
                  colors: colors,
                  title: l10n.payType,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _SelectableChip(
                            label: l10n.payHourly,
                            selected: _payType == PayType.hourly,
                            colors: colors,
                            expand: true,
                            onTap: () =>
                                setState(() => _payType = PayType.hourly),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _SelectableChip(
                            label: l10n.payFixed,
                            selected: _payType == PayType.fixed,
                            colors: colors,
                            expand: true,
                            onTap: () =>
                                setState(() => _payType = PayType.fixed),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_payType == PayType.hourly)
                      TextField(
                        controller: _hourlyRateCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          color: colors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          labelText: l10n.hourlyRate,
                          suffixText: currencySymbol(currency),
                          hintText: jobRate > 0
                              ? (l10n.isRu
                                  ? 'По умолчанию: ${l10n.formatMoney(jobRate, currency)}/ч'
                                  : 'Default: ${l10n.formatMoney(jobRate, currency)}/h')
                              : (l10n.isRu
                                  ? 'Как у работы'
                                  : 'Use job default'),
                        ),
                      )
                    else
                      TextField(
                        controller: _fixedPayCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => setState(() {}),
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          color: colors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          labelText: l10n.fixedPay,
                          suffixText: currencySymbol(currency),
                        ),
                      ),
                    const SizedBox(height: 12),
                    _fieldLabel(l10n.overtimeMultiplier, colors),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final mult in _overtimePresets)
                          _SelectableChip(
                            label: '${_formatNum(mult)}x',
                            selected: ((_parseDouble(_overtimeMultCtrl.text) ??
                                            1.5) -
                                        mult)
                                    .abs() <
                                0.01,
                            colors: colors,
                            onTap: () => setState(() {
                              _overtimeMultCtrl.text = _formatNum(mult);
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _overtimeMultCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              color: colors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              labelText: l10n.isRu ? 'Множитель' : 'Multiplier',
                              suffixText: 'x',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _bonusCtrl,
                            keyboardType:
                                const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            onChanged: (_) => setState(() {}),
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              color: colors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              labelText: l10n.bonusPerShift,
                              suffixText: currencySymbol(currency),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Alarm card
                _EditorSectionCard(
                  colors: colors,
                  title: l10n.alarm,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final preset in _alarmPresets)
                          _SelectableChip(
                            label: _formatAlarmLabel(preset, l10n),
                            selected: _alarmOffsetMinutes == preset,
                            colors: colors,
                            onTap: () =>
                                setState(() => _alarmOffsetMinutes = preset),
                          ),
                        _SelectableChip(
                          label: (_alarmOffsetMinutes != null &&
                                  !_alarmPresets.contains(_alarmOffsetMinutes))
                              ? _formatAlarmLabel(_alarmOffsetMinutes, l10n)
                              : (l10n.isRu ? 'Своё...' : 'Custom...'),
                          selected: _alarmOffsetMinutes != null &&
                              !_alarmPresets.contains(_alarmOffsetMinutes),
                          colors: colors,
                          onTap: () => _pickCustomAlarm(l10n, colors),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                // Details card
                _EditorSectionCard(
                  colors: colors,
                  title: l10n.isRu ? 'Дополнительно' : 'Details',
                  children: [
                    TextField(
                      controller: _locationCtrl,
                      textCapitalization: TextCapitalization.sentences,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        color: colors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        labelText: l10n.location,
                        prefixIcon: const Icon(Icons.location_on_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _notesCtrl,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        color: colors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        labelText: l10n.notes,
                        alignLabelWithHint: true,
                      ),
                    ),
                  ],
                ),

                if (_isEditing) ...[
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            final tpl = widget.template!;
                            store.archiveTemplate(
                              tpl.id,
                              archived: !tpl.isArchived,
                            );
                            Navigator.of(context).pop();
                          },
                          icon: Icon(
                            widget.template!.isArchived
                                ? Icons.unarchive_rounded
                                : Icons.archive_outlined,
                            size: 18,
                          ),
                          label: Text(
                            widget.template!.isArchived
                                ? (l10n.isRu ? 'Из архива' : 'Unarchive')
                                : l10n.archived,
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: colors.textPrimary,
                            side: BorderSide(color: colors.divider),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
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
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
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

  Widget _buildLivePreview(
    ShiftTemplate preview,
    SmenaColors colors,
    SmenaL10n l10n,
    bool use24h,
    String currency,
    double estPay,
  ) {
    final pillColor = Color(preview.colorValue);
    final pillTextColor =
        pillColor.computeLuminance() > 0.62 ? Colors.black : Colors.white;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.glassBorder, width: 0.6),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: pillColor,
              shape: BoxShape.circle,
            ),
            child: Icon(
              SmenaIcons.iconFor(preview.iconKey),
              size: 20,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  preview.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  preview.isAllDay
                      ? l10n.allDay
                      : '${preview.formattedTimeRange(use24h, allDayLabel: l10n.allDay)} • ${l10n.formatHoursDecimal(preview.netHours)}'
                          '${estPay > 0 ? ' • ≈ ${l10n.formatMoney(estPay, currency)}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 12.5,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // Mini calendar cell preview pill
          Container(
            width: 58,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
            decoration: BoxDecoration(
              color: colors.surfaceElevated,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              children: [
                Text(
                  '15',
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                  decoration: BoxDecoration(
                    color: pillColor,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    preview.shortLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: pillTextColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _fieldLabel(String text, SmenaColors colors) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: smenaFontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: colors.textSecondary,
      ),
    );
  }
}

class _EditorSectionCard extends StatelessWidget {
  const _EditorSectionCard({
    required this.colors,
    required this.title,
    required this.children,
  });

  final SmenaColors colors;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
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
            title,
            style: TextStyle(
              fontFamily: smenaFontFamily,
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}

class _CircleCloseButton extends StatelessWidget {
  const _CircleCloseButton({required this.colors, required this.onTap});

  final SmenaColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: colors.surfaceElevated,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(Icons.close_rounded, size: 20, color: colors.textPrimary),
        ),
      ),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: selected
              ? Border.all(color: Colors.white, width: 2.5)
              : null,
          boxShadow: selected
              ? [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8)]
              : null,
        ),
        child: selected
            ? Icon(
                Icons.check_rounded,
                size: 18,
                color: color.computeLuminance() > 0.65
                    ? Colors.black
                    : Colors.white,
              )
            : null,
      ),
    );
  }
}

class _SelectableChip extends StatelessWidget {
  const _SelectableChip({
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
    this.leadingColor,
    this.expand = false,
  });

  final String label;
  final bool selected;
  final SmenaColors colors;
  final VoidCallback onTap;
  final Color? leadingColor;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final child = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
      decoration: BoxDecoration(
        color: selected ? colors.todayFill : colors.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (leadingColor != null) ...[
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: leadingColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? colors.todayText : colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );

    return GestureDetector(onTap: onTap, child: child);
  }
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({
    required this.label,
    required this.value,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final String value;
  final SmenaColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: colors.surfaceElevated,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 12,
                  color: colors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
