import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/smena_l10n.dart';
import '../../models/models.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

enum _HorizonOption {
  endOfMonth,
  threeMonths,
  sixMonths,
  oneYear,
  twoYears,
  custom,
}

class ApplyRotationSheet extends StatefulWidget {
  const ApplyRotationSheet({super.key, required this.rotation});

  final RotationPattern rotation;

  static Future<int?> show(
    BuildContext context, {
    required RotationPattern rotation,
  }) {
    return showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ApplyRotationSheet(rotation: rotation),
    );
  }

  @override
  State<ApplyRotationSheet> createState() => _ApplyRotationSheetState();
}

class _ApplyRotationSheetState extends State<ApplyRotationSheet> {
  late String _startDateKey;
  late String _endDateKey;
  _HorizonOption _horizon = _HorizonOption.threeMonths;
  bool _replaceExisting = true;

  @override
  void initState() {
    super.initState();
    final store = context.read<SmenaStore>();
    _startDateKey = store.selectedDateKey;
    _endDateKey = _computeEndDate(_startDateKey, _horizon);
  }

  String _computeEndDate(String startKey, _HorizonOption option) {
    final dt = DateKeyUtils.parseDateKey(startKey);
    return switch (option) {
      _HorizonOption.endOfMonth => DateKeyUtils.monthEndKey(dt.year, dt.month),
      _HorizonOption.threeMonths => DateKeyUtils.addDays(
          DateKeyUtils.addMonths(startKey, 3),
          -1,
        ),
      _HorizonOption.sixMonths => DateKeyUtils.addDays(
          DateKeyUtils.addMonths(startKey, 6),
          -1,
        ),
      _HorizonOption.oneYear => DateKeyUtils.addDays(
          DateKeyUtils.addMonths(startKey, 12),
          -1,
        ),
      _HorizonOption.twoYears => DateKeyUtils.addDays(
          DateKeyUtils.addMonths(startKey, 24),
          -1,
        ),
      _HorizonOption.custom => _endDateKey.compareTo(startKey) >= 0
          ? _endDateKey
          : startKey,
    };
  }

  Future<void> _pickStartDate() async {
    final initial = DateKeyUtils.parseDateKey(_startDateKey);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (picked == null) return;
    setState(() {
      _startDateKey = DateKeyUtils.toDateKey(picked);
      if (_horizon == _HorizonOption.custom) {
        if (_endDateKey.compareTo(_startDateKey) < 0) {
          _endDateKey = _startDateKey;
        }
      } else {
        _endDateKey = _computeEndDate(_startDateKey, _horizon);
      }
    });
  }

  Future<void> _pickCustomEndDate() async {
    final start = DateKeyUtils.parseDateKey(_startDateKey);
    final initial = DateKeyUtils.parseDateKey(_endDateKey);
    final safeInitial = initial.isBefore(start) ? start : initial;
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(
        safeInitial.year,
        safeInitial.month,
        safeInitial.day,
      ),
      firstDate: DateTime(start.year, start.month, start.day),
      lastDate: DateTime(2045),
    );
    if (picked == null) return;
    setState(() {
      _horizon = _HorizonOption.custom;
      _endDateKey = DateKeyUtils.toDateKey(picked);
    });
  }

  int _estimateShiftCount() {
    final steps = widget.rotation.steps;
    if (steps.isEmpty) return 0;
    final totalDays = DateKeyUtils.daysBetween(_startDateKey, _endDateKey);
    if (totalDays < 0) return 0;
    var count = 0;
    for (var i = 0; i <= totalDays; i++) {
      if (steps[i % steps.length] != null) count++;
    }
    return count;
  }

  void _apply(SmenaStore store, SmenaL10n l10n) {
    final created = store.applyRotation(
      widget.rotation,
      _startDateKey,
      _endDateKey,
      replaceExisting: _replaceExisting,
    );
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop(created);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          l10n.isRu
              ? 'Добавлено смен: $created (${l10n.formatShortDate(_startDateKey)} — ${l10n.formatShortDate(_endDateKey)})'
              : 'Added $created shifts (${l10n.formatShortDate(_startDateKey)} – ${l10n.formatShortDate(_endDateKey)})',
        ),
      ),
    );
  }

  String _horizonLabel(_HorizonOption opt, SmenaL10n l10n) {
    return switch (opt) {
      _HorizonOption.endOfMonth => l10n.isRu ? 'Конец месяца' : 'End of month',
      _HorizonOption.threeMonths => l10n.isRu ? '3 мес' : '3 mo',
      _HorizonOption.sixMonths => l10n.isRu ? '6 мес' : '6 mo',
      _HorizonOption.oneYear => l10n.isRu ? '1 год' : '1 yr',
      _HorizonOption.twoYears => l10n.isRu ? '2 года' : '2 yrs',
      _HorizonOption.custom => l10n.isRu ? 'Своя дата' : 'Custom',
    };
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final colors = SmenaColors.of(context);
    final l10n = store.l10n;
    final totalDays = DateKeyUtils.daysBetween(_startDateKey, _endDateKey) + 1;
    final estimatedShifts = _estimateShiftCount();
    final screenH = MediaQuery.sizeOf(context).height;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    return Container(
      constraints: BoxConstraints(maxHeight: screenH * 0.92),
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.applyRotation,
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        '${widget.rotation.name} • ${widget.rotation.cycleLength} ${l10n.cycleDays}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 13,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 16 + bottomPad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Date selection card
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
                        Row(
                          children: [
                            Expanded(
                              child: _DateButton(
                                label: l10n.startDate,
                                value: l10n.formatShortDate(_startDateKey),
                                sub: _startDateKey.substring(0, 4),
                                colors: colors,
                                onTap: _pickStartDate,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _DateButton(
                                label: l10n.endDate,
                                value: l10n.formatShortDate(_endDateKey),
                                sub: _endDateKey.substring(0, 4),
                                colors: colors,
                                onTap: _pickCustomEndDate,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final opt in _HorizonOption.values)
                              GestureDetector(
                                onTap: () {
                                  if (opt == _HorizonOption.custom) {
                                    _pickCustomEndDate();
                                  } else {
                                    setState(() {
                                      _horizon = opt;
                                      _endDateKey =
                                          _computeEndDate(_startDateKey, opt);
                                    });
                                  }
                                },
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 140),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _horizon == opt
                                        ? colors.todayFill
                                        : colors.surfaceElevated,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(
                                    _horizonLabel(opt, l10n),
                                    style: TextStyle(
                                      fontFamily: smenaFontFamily,
                                      fontSize: 13,
                                      fontWeight: _horizon == opt
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: _horizon == opt
                                          ? colors.todayText
                                          : colors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceElevated,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            l10n.isRu
                                ? 'Период: $totalDays дн. • будет создано $estimatedShifts смен'
                                : 'Span: $totalDays days • $estimatedShifts shifts to create',
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Replace vs Add toggle
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: colors.surfaceCard,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: colors.glassBorder, width: 0.5),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _ModePill(
                            label: l10n.isRu
                                ? 'Заменять смены'
                                : 'Replace existing',
                            selected: _replaceExisting,
                            colors: colors,
                            onTap: () => setState(() => _replaceExisting = true),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: _ModePill(
                            label: l10n.isRu ? 'Добавлять' : 'Add on top',
                            selected: !_replaceExisting,
                            colors: colors,
                            onTap: () =>
                                setState(() => _replaceExisting = false),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Live 2-week preview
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
                          l10n.isRu
                              ? 'Первые 2 недели'
                              : 'First 2 weeks preview',
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildTwoWeekPreview(store, colors, l10n),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  SizedBox(
                    height: 52,
                    child: FilledButton(
                      onPressed: widget.rotation.steps.isEmpty
                          ? null
                          : () => _apply(store, l10n),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accentBlue,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(26),
                        ),
                      ),
                      child: Text(
                        l10n.applyRotation,
                        style: const TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTwoWeekPreview(
    SmenaStore store,
    SmenaColors colors,
    SmenaL10n l10n,
  ) {
    final steps = widget.rotation.steps;
    Widget buildWeekRow(int weekOffset) {
      return Row(
        children: [
          for (var i = 0; i < 7; i++) ...[
            Expanded(
              child: _buildDayPreviewCell(
                dayOffset: weekOffset * 7 + i,
                steps: steps,
                store: store,
                colors: colors,
                l10n: l10n,
              ),
            ),
            if (i < 6) const SizedBox(width: 4),
          ],
        ],
      );
    }

    return Column(
      children: [
        buildWeekRow(0),
        const SizedBox(height: 6),
        buildWeekRow(1),
      ],
    );
  }

  Widget _buildDayPreviewCell({
    required int dayOffset,
    required List<String?> steps,
    required SmenaStore store,
    required SmenaColors colors,
    required SmenaL10n l10n,
  }) {
    final key = DateKeyUtils.addDays(_startDateKey, dayOffset);
    final dt = DateKeyUtils.parseDateKey(key);
    final tplId = steps.isNotEmpty ? steps[dayOffset % steps.length] : null;
    final tpl = tplId != null ? store.templateById(tplId) : null;
    final pillColor = tpl != null ? Color(tpl.colorValue) : colors.surfaceElevated;
    final pillFg = tpl != null
        ? (pillColor.computeLuminance() > 0.62 ? Colors.black : Colors.white)
        : colors.textMuted;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 3),
      decoration: BoxDecoration(
        color: colors.surfaceElevated.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            l10n.weekdayShort(dt.weekday),
            style: TextStyle(
              fontFamily: smenaFontFamily,
              fontSize: 10,
              color: colors.textMuted,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            '${dt.day}',
            style: TextStyle(
              fontFamily: smenaFontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
            decoration: BoxDecoration(
              color: pillColor,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              tpl != null ? tpl.shortLabel : '—',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: pillFg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({
    required this.label,
    required this.value,
    required this.sub,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final String value;
  final String sub;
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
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
              const SizedBox(height: 3),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: colors.textPrimary,
                ),
              ),
              Text(
                sub,
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 11.5,
                  color: colors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.label,
    required this.selected,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final SmenaColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? colors.todayFill : Colors.transparent,
          borderRadius: BorderRadius.circular(13),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: smenaFontFamily,
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? colors.todayText : colors.textSecondary,
          ),
        ),
      ),
    );
  }
}
