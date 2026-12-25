import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/custom_report.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

Future<void> showReportEditorSheet(
  BuildContext context, {
  CustomReport? existing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => ReportEditorSheet(existing: existing),
  );
}

class ReportEditorSheet extends StatefulWidget {
  const ReportEditorSheet({super.key, this.existing});

  final CustomReport? existing;

  @override
  State<ReportEditorSheet> createState() => _ReportEditorSheetState();
}

class _ReportEditorSheetState extends State<ReportEditorSheet> {
  late final TextEditingController _nameController;
  late int _colorValue;
  late Set<String> _selectedJobIds;
  late Set<String> _selectedTemplateIds;
  late bool _showHours;
  late bool _showEarnings;
  late bool _showCount;
  late bool _showOvertime;
  late bool _showBonuses;
  late bool _showUnpaidBreaks;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?.name ?? '');
    _colorValue = e?.colorValue ?? smenaPaletteColors[3].toARGB32();
    _selectedJobIds = Set<String>.from(e?.jobIds ?? const []);
    _selectedTemplateIds = Set<String>.from(e?.templateIds ?? const []);
    _showHours = e?.showHours ?? true;
    _showEarnings = e?.showEarnings ?? true;
    _showCount = e?.showCount ?? true;
    _showOvertime = e?.showOvertime ?? true;
    _showBonuses = e?.showBonuses ?? true;
    _showUnpaidBreaks = e?.showUnpaidBreaks ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save(SmenaStore store) {
    final l10n = store.l10n;
    final rawName = _nameController.text.trim();
    final name = rawName.isEmpty
        ? (l10n.isRu ? 'Мой отчет' : 'My Report')
        : rawName;

    if (_isEditing) {
      store.updateReport(
        widget.existing!.copyWith(
          name: name,
          colorValue: _colorValue,
          jobIds: _selectedJobIds.toList(),
          templateIds: _selectedTemplateIds.toList(),
          showHours: _showHours,
          showEarnings: _showEarnings,
          showCount: _showCount,
          showOvertime: _showOvertime,
          showBonuses: _showBonuses,
          showUnpaidBreaks: _showUnpaidBreaks,
        ),
      );
    } else {
      store.addReport(
        CustomReport(
          id: '',
          name: name,
          colorValue: _colorValue,
          jobIds: _selectedJobIds.toList(),
          templateIds: _selectedTemplateIds.toList(),
          showHours: _showHours,
          showEarnings: _showEarnings,
          showCount: _showCount,
          showOvertime: _showOvertime,
          showBonuses: _showBonuses,
          showUnpaidBreaks: _showUnpaidBreaks,
        ),
      );
    }
    Navigator.of(context).pop();
  }

  Future<void> _confirmDelete(SmenaStore store) async {
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surfaceCard,
        title: Text(
          l10n.isRu ? 'Удалить отчет?' : 'Delete report?',
          style: TextStyle(color: colors.textPrimary),
        ),
        content: Text(
          widget.existing!.name,
          style: TextStyle(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: colors.shiftDayRed),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      store.deleteReport(widget.existing!.id);
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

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
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _isEditing
                        ? (l10n.isRu ? 'Редактировать отчет' : 'Edit report')
                        : (l10n.isRu ? 'Новый отчет' : 'New report'),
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
              padding: EdgeInsets.fromLTRB(20, 8, 20, 20 + bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _SectionLabel(
                    l10n.isRu ? 'Название' : 'Report name',
                    colors: colors,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.sentences,
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      color: colors.textPrimary,
                      fontSize: 16,
                    ),
                    decoration: InputDecoration(
                      hintText: l10n.isRu
                          ? 'Например: Основная работа'
                          : 'e.g. Main job summary',
                    ),
                  ),
                  const SizedBox(height: 20),
                  _SectionLabel(l10n.color, colors: colors),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: smenaPaletteColors.map((swatch) {
                      final val = swatch.toARGB32();
                      final selected = val == _colorValue;
                      return GestureDetector(
                        onTap: () => setState(() => _colorValue = val),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: swatch,
                            shape: BoxShape.circle,
                            border: selected
                                ? Border.all(
                                    color: colors.textPrimary,
                                    width: 2.5,
                                  )
                                : Border.all(
                                    color: colors.glassBorder,
                                    width: 0.5,
                                  ),
                          ),
                          child: selected
                              ? const Icon(
                                  Icons.check_rounded,
                                  size: 18,
                                  color: Colors.white,
                                )
                              : null,
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 22),
                  _SectionLabel(
                    l10n.isRu
                        ? 'Работы (пусто = все)'
                        : 'Jobs (empty = all)',
                    colors: colors,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _ScopeChip(
                        label: l10n.all,
                        color: Color(_colorValue),
                        selected: _selectedJobIds.isEmpty,
                        colors: colors,
                        onTap: () => setState(() => _selectedJobIds.clear()),
                      ),
                      ...store.jobs.map((job) {
                        final isSelected = _selectedJobIds.contains(job.id);
                        return _ScopeChip(
                          label: job.name,
                          color: Color(job.colorValue),
                          selected: isSelected,
                          colors: colors,
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selectedJobIds.remove(job.id);
                              } else {
                                _selectedJobIds.add(job.id);
                              }
                            });
                          },
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _SectionLabel(
                    l10n.isRu
                        ? 'Шаблоны смен (пусто = все)'
                        : 'Shift templates (empty = all)',
                    colors: colors,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _ScopeChip(
                        label: l10n.all,
                        color: Color(_colorValue),
                        selected: _selectedTemplateIds.isEmpty,
                        colors: colors,
                        onTap: () =>
                            setState(() => _selectedTemplateIds.clear()),
                      ),
                      ...store.templates.map((tpl) {
                        final isSelected =
                            _selectedTemplateIds.contains(tpl.id);
                        return _ScopeChip(
                          label: tpl.name,
                          color: Color(tpl.colorValue),
                          selected: isSelected,
                          colors: colors,
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                _selectedTemplateIds.remove(tpl.id);
                              } else {
                                _selectedTemplateIds.add(tpl.id);
                              }
                            });
                          },
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _SectionLabel(
                    l10n.isRu ? 'Показатели' : 'Metrics',
                    colors: colors,
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: colors.glassBorder, width: 0.5),
                    ),
                    child: Column(
                      children: [
                        _MetricSwitchRow(
                          title: l10n.totalHours,
                          icon: Icons.schedule_rounded,
                          value: _showHours,
                          colors: colors,
                          onChanged: (v) => setState(() => _showHours = v),
                        ),
                        Divider(height: 0.5, color: colors.divider),
                        _MetricSwitchRow(
                          title: l10n.totalEarnings,
                          icon: Icons.payments_rounded,
                          value: _showEarnings,
                          colors: colors,
                          onChanged: (v) => setState(() => _showEarnings = v),
                        ),
                        Divider(height: 0.5, color: colors.divider),
                        _MetricSwitchRow(
                          title: l10n.isRu ? 'Количество смен' : 'Shift count',
                          icon: Icons.event_available_rounded,
                          value: _showCount,
                          colors: colors,
                          onChanged: (v) => setState(() => _showCount = v),
                        ),
                        Divider(height: 0.5, color: colors.divider),
                        _MetricSwitchRow(
                          title: l10n.overtime,
                          icon: Icons.more_time_rounded,
                          value: _showOvertime,
                          colors: colors,
                          onChanged: (v) => setState(() => _showOvertime = v),
                        ),
                        Divider(height: 0.5, color: colors.divider),
                        _MetricSwitchRow(
                          title: l10n.bonusEarnings,
                          icon: Icons.star_rounded,
                          value: _showBonuses,
                          colors: colors,
                          onChanged: (v) => setState(() => _showBonuses = v),
                        ),
                        Divider(height: 0.5, color: colors.divider),
                        _MetricSwitchRow(
                          title: l10n.unpaidBreak,
                          icon: Icons.free_breakfast_rounded,
                          value: _showUnpaidBreaks,
                          colors: colors,
                          onChanged: (v) =>
                              setState(() => _showUnpaidBreaks = v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () => _save(store),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colors.accentBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(26),
                        ),
                      ),
                      child: Text(
                        l10n.save,
                        style: const TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  if (_isEditing) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 44,
                      child: TextButton.icon(
                        onPressed: () => _confirmDelete(store),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: colors.shiftDayRed,
                          size: 20,
                        ),
                        label: Text(
                          l10n.delete,
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            color: colors.shiftDayRed,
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text, {required this.colors});

  final String text;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: smenaFontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: colors.textSecondary,
        letterSpacing: 0.2,
      ),
    );
  }
}

class _ScopeChip extends StatelessWidget {
  const _ScopeChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final SmenaColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.22)
              : colors.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : colors.glassBorder,
            width: selected ? 1.2 : 0.6,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? colors.textPrimary : colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricSwitchRow extends StatelessWidget {
  const _MetricSwitchRow({
    required this.title,
    required this.icon,
    required this.value,
    required this.colors,
    required this.onChanged,
  });

  final String title;
  final IconData icon;
  final bool value;
  final SmenaColors colors;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        children: [
          Icon(icon, size: 19, color: colors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 15,
                color: colors.textPrimary,
              ),
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
