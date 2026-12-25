import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/smena_l10n.dart';
import '../../models/models.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';
import 'apply_rotation_sheet.dart';
import 'job_editor_sheet.dart';
import 'rotation_editor_sheet.dart';
import 'shift_template_editor.dart';

class TemplatesScreen extends StatefulWidget {
  const TemplatesScreen({super.key, this.initialSegment = 0});

  final int initialSegment;

  @override
  State<TemplatesScreen> createState() => _TemplatesScreenState();
}

class _TemplatesScreenState extends State<TemplatesScreen> {
  late int _segment;
  bool _isReordering = false;
  bool _showArchived = false;

  @override
  void initState() {
    super.initState();
    _segment = widget.initialSegment.clamp(0, 2);
  }

  @override
  void didUpdateWidget(covariant TemplatesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSegment != widget.initialSegment) {
      _segment = widget.initialSegment.clamp(0, 2);
    }
  }

  void _haptic(SmenaStore store) {
    if (store.settings.hapticsAndClicksEnabled) {
      HapticFeedback.selectionClick();
    }
  }

  Future<void> _openShiftEditor({
    ShiftTemplate? template,
    String? initialJobId,
  }) async {
    await ShiftTemplateEditor.show(
      context,
      template: template,
      initialJobId: initialJobId,
    );
  }

  Future<void> _openJobEditor({Job? job}) async {
    await JobEditorSheet.show(context, job: job);
  }

  Future<void> _openRotationEditor({RotationPattern? rotation}) async {
    await RotationEditorSheet.show(context, rotation: rotation);
  }

  Future<void> _openApplyRotation(RotationPattern rotation) async {
    await ApplyRotationSheet.show(context, rotation: rotation);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final colors = SmenaColors.of(context);
    final l10n = store.l10n;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(colors, l10n, store),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: _SegmentedPillControl(
                selectedIndex: _segment,
                labels: [
                  l10n.segmentShifts,
                  l10n.segmentJobs,
                  l10n.segmentRotations,
                ],
                onChanged: (index) {
                  _haptic(store);
                  setState(() {
                    _segment = index;
                    if (_segment != 0) _isReordering = false;
                  });
                },
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: switch (_segment) {
                  0 => _buildShiftsTab(store, colors, l10n, bottomInset),
                  1 => _buildJobsTab(store, colors, l10n, bottomInset),
                  _ => _buildRotationsTab(store, colors, l10n, bottomInset),
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(SmenaColors colors, SmenaL10n l10n, SmenaStore store) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              l10n.templatesTitle,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 34,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.6,
                height: 1.1,
                color: colors.textPrimary,
              ),
            ),
          ),
          if (_segment == 0)
            Tooltip(
              message: l10n.reorder,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    _haptic(store);
                    setState(() => _isReordering = !_isReordering);
                  },
                  borderRadius: BorderRadius.circular(24),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isReordering
                          ? colors.todayFill
                          : (isDark
                              ? const Color(0xFF1C1C1F)
                              : colors.surfaceCard),
                      border: Border.all(
                        color: _isReordering
                            ? Colors.transparent
                            : colors.glassBorder,
                        width: 0.75,
                      ),
                    ),
                    child: Icon(
                      _isReordering
                          ? Icons.check_rounded
                          : Icons.swap_vert_rounded,
                      size: 22,
                      color: _isReordering
                          ? colors.todayText
                          : colors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildShiftsTab(
    SmenaStore store,
    SmenaColors colors,
    SmenaL10n l10n,
    double bottomInset,
  ) {
    final jobs = store.jobs;
    final archived =
        store.templates.where((t) => t.isArchived).toList(growable: false);
    final use24h = store.settings.use24HourFormat;

    return ListView(
      key: const ValueKey('tab_shifts'),
      padding: EdgeInsets.fromLTRB(16, 4, 16, 112 + bottomInset),
      children: [
        if (_isReordering)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
            child: Row(
              children: [
                Icon(
                  Icons.drag_indicator_rounded,
                  size: 16,
                  color: colors.accentBlue,
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.isRu
                      ? 'Перетаскивайте смены, чтобы изменить порядок'
                      : 'Drag shifts to change their order',
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 13,
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        for (final job in jobs) ...[
          _buildJobShiftsSection(store, job, colors, l10n, use24h),
          const SizedBox(height: 22),
        ],
        if (archived.isNotEmpty) _buildArchivedSection(store, archived, colors, l10n, use24h),
      ],
    );
  }

  Widget _buildJobShiftsSection(
    SmenaStore store,
    Job job,
    SmenaColors colors,
    SmenaL10n l10n,
    bool use24h,
  ) {
    final jobTemplates = store.activeTemplates
        .where((t) => t.jobId == job.id)
        .toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 2, 8, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  job.name,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              if (!job.isVisible)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.visibility_off_rounded,
                        size: 13,
                        color: colors.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        l10n.isRu ? 'Скрыта' : 'Hidden',
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        _GroupedCard(
          colors: colors,
          child: Column(
            children: [
              if (_isReordering && jobTemplates.length > 1)
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: jobTemplates.length,
                  proxyDecorator: (child, index, animation) {
                    return Material(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(18),
                      elevation: 6,
                      shadowColor: Colors.black54,
                      child: child,
                    );
                  },
                  onReorderItem: (oldIndex, newIndex) {
                    _haptic(store);
                    _reorderJobTemplates(store, job.id, oldIndex, newIndex);
                  },
                  itemBuilder: (context, index) {
                    final tpl = jobTemplates[index];
                    return Column(
                      key: ValueKey('reorder_${tpl.id}'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _ShiftTemplateRow(
                          template: tpl,
                          colors: colors,
                          l10n: l10n,
                          use24h: use24h,
                          isReordering: true,
                          reorderIndex: index,
                          onTap: () => _openShiftEditor(template: tpl),
                        ),
                        _insetDivider(colors),
                      ],
                    );
                  },
                )
              else
                for (var i = 0; i < jobTemplates.length; i++) ...[
                  _ShiftTemplateRow(
                    template: jobTemplates[i],
                    colors: colors,
                    l10n: l10n,
                    use24h: use24h,
                    isReordering: _isReordering,
                    reorderIndex: i,
                    onTap: () => _openShiftEditor(template: jobTemplates[i]),
                  ),
                  _insetDivider(colors),
                ],
              _AddActionRow(
                label: l10n.addShift,
                colors: colors,
                onTap: () {
                  _haptic(store);
                  _openShiftEditor(initialJobId: job.id);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _reorderJobTemplates(
    SmenaStore store,
    String jobId,
    int oldLocalIndex,
    int adjustedLocal,
  ) {
    if (adjustedLocal == oldLocalIndex) return;

    final all = store.templates;
    final globalIndices = <int>[];
    for (var i = 0; i < all.length; i++) {
      if (!all[i].isArchived && all[i].jobId == jobId) {
        globalIndices.add(i);
      }
    }
    if (oldLocalIndex < 0 ||
        oldLocalIndex >= globalIndices.length ||
        adjustedLocal < 0 ||
        adjustedLocal >= globalIndices.length) {
      return;
    }

    final fromGlobal = globalIndices[oldLocalIndex];
    final toGlobal = oldLocalIndex < adjustedLocal
        ? globalIndices[adjustedLocal] + 1
        : globalIndices[adjustedLocal];
    store.reorderTemplates(fromGlobal, toGlobal);
  }

  Widget _buildArchivedSection(
    SmenaStore store,
    List<ShiftTemplate> archived,
    SmenaColors colors,
    SmenaL10n l10n,
    bool use24h,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () => setState(() => _showArchived = !_showArchived),
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            child: Row(
              children: [
                Icon(
                  Icons.archive_outlined,
                  size: 18,
                  color: colors.textSecondary,
                ),
                const SizedBox(width: 8),
                Text(
                  '${l10n.archived} (${archived.length})',
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colors.textSecondary,
                  ),
                ),
                const Spacer(),
                Icon(
                  _showArchived
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: colors.textSecondary,
                ),
              ],
            ),
          ),
        ),
        if (_showArchived)
          _GroupedCard(
            colors: colors,
            child: Column(
              children: [
                for (var i = 0; i < archived.length; i++) ...[
                  _ArchivedTemplateRow(
                    template: archived[i],
                    colors: colors,
                    l10n: l10n,
                    use24h: use24h,
                    onRestore: () {
                      _haptic(store);
                      store.archiveTemplate(archived[i].id, archived: false);
                    },
                    onTap: () => _openShiftEditor(template: archived[i]),
                  ),
                  if (i < archived.length - 1) _insetDivider(colors),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildJobsTab(
    SmenaStore store,
    SmenaColors colors,
    SmenaL10n l10n,
    double bottomInset,
  ) {
    final jobs = store.jobs;

    return ListView(
      key: const ValueKey('tab_jobs'),
      padding: EdgeInsets.fromLTRB(16, 4, 16, 112 + bottomInset),
      children: [
        _GroupedCard(
          colors: colors,
          child: Column(
            children: [
              for (var i = 0; i < jobs.length; i++) ...[
                _JobRow(
                  job: jobs[i],
                  templateCount: store.activeTemplates
                      .where((t) => t.jobId == jobs[i].id)
                      .length,
                  colors: colors,
                  l10n: l10n,
                  onToggleVisible: () {
                    _haptic(store);
                    store.toggleJobVisibility(jobs[i].id);
                  },
                  onTap: () => _openJobEditor(job: jobs[i]),
                ),
                _insetDivider(colors),
              ],
              _AddActionRow(
                label: l10n.addJob,
                colors: colors,
                onTap: () {
                  _haptic(store);
                  _openJobEditor();
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRotationsTab(
    SmenaStore store,
    SmenaColors colors,
    SmenaL10n l10n,
    double bottomInset,
  ) {
    final custom = store.rotations.where((r) => !r.isPreset).toList();
    final presets = store.rotations.where((r) => r.isPreset).toList();

    return ListView(
      key: const ValueKey('tab_rotations'),
      padding: EdgeInsets.fromLTRB(16, 4, 16, 112 + bottomInset),
      children: [
        _GroupedCard(
          colors: colors,
          child: _AddActionRow(
            label: l10n.isRu ? 'Создать чередование' : 'Create rotation',
            colors: colors,
            onTap: () {
              _haptic(store);
              _openRotationEditor();
            },
          ),
        ),
        if (custom.isNotEmpty) ...[
          const SizedBox(height: 22),
          _sectionTitle(l10n.customRotations, colors),
          for (final rot in custom) ...[
            _RotationCard(
              rotation: rot,
              store: store,
              colors: colors,
              l10n: l10n,
              onApply: () {
                _haptic(store);
                _openApplyRotation(rot);
              },
              onTap: () => _openRotationEditor(rotation: rot),
            ),
            const SizedBox(height: 12),
          ],
        ],
        if (presets.isNotEmpty) ...[
          const SizedBox(height: 20),
          _sectionTitle(l10n.presets, colors),
          for (final rot in presets) ...[
            _RotationCard(
              rotation: rot,
              store: store,
              colors: colors,
              l10n: l10n,
              onApply: () {
                _haptic(store);
                _openApplyRotation(rot);
              },
              onTap: () => _openRotationEditor(rotation: rot),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ],
    );
  }

  Widget _sectionTitle(String title, SmenaColors colors) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 10),
      child: Text(
        title,
        style: TextStyle(
          fontFamily: smenaFontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
          color: colors.textPrimary,
        ),
      ),
    );
  }

  Widget _insetDivider(SmenaColors colors) {
    return Padding(
      padding: const EdgeInsets.only(left: 68, right: 16),
      child: Divider(
        height: 0.6,
        thickness: 0.6,
        color: colors.divider.withValues(alpha: 0.7),
      ),
    );
  }
}

class _SegmentedPillControl extends StatelessWidget {
  const _SegmentedPillControl({
    required this.selectedIndex,
    required this.labels,
    required this.onChanged,
  });

  final int selectedIndex;
  final List<String> labels;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final trackColor =
        isDark ? const Color(0xFF161618) : const Color(0xFFE5E5EA);
    final activeColor = isDark ? const Color(0xFFFFFFFF) : const Color(0xFFFFFFFF);
    final activeTextColor = const Color(0xFF000000);
    final inactiveTextColor =
        isDark ? const Color(0xFFE5E5EA) : colors.textSecondary;

    return Container(
      height: 44,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark ? colors.glassBorder : Colors.transparent,
          width: 0.5,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segWidth = constraints.maxWidth / labels.length;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                left: segWidth * selectedIndex,
                top: 0,
                bottom: 0,
                width: segWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: BorderRadius.circular(19),
                    boxShadow: isDark
                        ? null
                        : const [
                            BoxShadow(
                              color: Color(0x18000000),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < labels.length; i++)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onChanged(i),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 180),
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 15,
                              fontWeight: i == selectedIndex
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: i == selectedIndex
                                  ? activeTextColor
                                  : inactiveTextColor,
                            ),
                            child: Text(
                              labels[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _GroupedCard extends StatelessWidget {
  const _GroupedCard({required this.colors, required this.child});

  final SmenaColors colors;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark ? const Color(0x14FFFFFF) : colors.glassBorder,
          width: 0.6,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _ShiftTemplateRow extends StatelessWidget {
  const _ShiftTemplateRow({
    required this.template,
    required this.colors,
    required this.l10n,
    required this.use24h,
    required this.isReordering,
    required this.reorderIndex,
    required this.onTap,
  });

  final ShiftTemplate template;
  final SmenaColors colors;
  final SmenaL10n l10n;
  final bool use24h;
  final bool isReordering;
  final int reorderIndex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final badgeColor = Color(template.colorValue);
    final subtitle = _buildSubtitle();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  SmenaIcons.iconFor(template.iconKey),
                  size: 19,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      template.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 14,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (isReordering)
                ReorderableDragStartListener(
                  index: reorderIndex,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Icon(
                      Icons.drag_handle_rounded,
                      size: 24,
                      color: colors.textSecondary,
                    ),
                  ),
                )
              else
                Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: colors.textSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _buildSubtitle() {
    if (template.isAllDay) return l10n.allDay;
    final range = template.formattedTimeRange(use24h, allDayLabel: l10n.allDay);
    final duration = l10n.formatHoursDecimal(template.grossHours);
    return '$range • $duration';
  }
}

class _ArchivedTemplateRow extends StatelessWidget {
  const _ArchivedTemplateRow({
    required this.template,
    required this.colors,
    required this.l10n,
    required this.use24h,
    required this.onRestore,
    required this.onTap,
  });

  final ShiftTemplate template;
  final SmenaColors colors;
  final SmenaL10n l10n;
  final bool use24h;
  final VoidCallback onRestore;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final badgeColor = Color(template.colorValue).withValues(alpha: 0.55);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: badgeColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  SmenaIcons.iconFor(template.iconKey),
                  size: 18,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      template.name,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 16,
                        color: colors.textSecondary,
                      ),
                    ),
                    Text(
                      template.isAllDay
                          ? l10n.allDay
                          : template.formattedTimeRange(
                              use24h,
                              allDayLabel: l10n.allDay,
                            ),
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 13,
                        color: colors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onRestore,
                child: Text(
                  l10n.isRu ? 'Вернуть' : 'Restore',
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    color: colors.accentBlue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddActionRow extends StatelessWidget {
  const _AddActionRow({
    required this.label,
    required this.colors,
    required this.onTap,
  });

  final String label;
  final SmenaColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: colors.todayFill,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.add_rounded,
                  size: 22,
                  color: colors.todayText,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 17,
                    fontWeight: FontWeight.w400,
                    color: colors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JobRow extends StatelessWidget {
  const _JobRow({
    required this.job,
    required this.templateCount,
    required this.colors,
    required this.l10n,
    required this.onToggleVisible,
    required this.onTap,
  });

  final Job job;
  final int templateCount;
  final SmenaColors colors;
  final SmenaL10n l10n;
  final VoidCallback onToggleVisible;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final symbol = currencySymbol(job.currencyCode);
    final rateText = job.defaultHourlyRate > 0
        ? '${l10n.formatMoney(job.defaultHourlyRate, job.currencyCode)}/${l10n.hoursShort}'
        : '${job.currencyCode} ($symbol)';
    final countText = l10n.isRu ? '$templateCount шабл.' : '$templateCount tpl.';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Color(job.colorValue),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.work_rounded,
                  size: 18,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                        color: job.isVisible
                            ? colors.textPrimary
                            : colors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$rateText • $countText',
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 14,
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onToggleVisible,
                tooltip: l10n.visible,
                icon: Icon(
                  job.isVisible
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  size: 20,
                  color:
                      job.isVisible ? colors.accentBlue : colors.textMuted,
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 22,
                color: colors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RotationCard extends StatelessWidget {
  const _RotationCard({
    required this.rotation,
    required this.store,
    required this.colors,
    required this.l10n,
    required this.onApply,
    required this.onTap,
  });

  final RotationPattern rotation;
  final SmenaStore store;
  final SmenaColors colors;
  final SmenaL10n l10n;
  final VoidCallback onApply;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final steps = rotation.steps;
    final previewCount = math.min(steps.length, 28);
    final workDays = steps.where((s) => s != null).length;

    return _GroupedCard(
      colors: colors,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 15, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rotation.name,
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${rotation.cycleLength} ${l10n.cycleDays} • '
                            '${l10n.isRu ? '$workDays раб.' : '$workDays work'}'
                            '${rotation.description.isNotEmpty ? ' • ${rotation.description}' : ''}',
                            maxLines: 2,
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
                    const SizedBox(width: 8),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: colors.textMuted,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    for (var i = 0; i < previewCount; i++)
                      _StepDot(
                        template: steps[i] != null
                            ? store.templateById(steps[i]!)
                            : null,
                        colors: colors,
                      ),
                    if (steps.length > previewCount)
                      Text(
                        '+${steps.length - previewCount}',
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 11,
                          color: colors.textMuted,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: _buildLegend(colors),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: onApply,
                      icon: const Icon(Icons.event_repeat_rounded, size: 17),
                      label: Text(
                        l10n.apply,
                        style: const TextStyle(
                          fontFamily: smenaFontFamily,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: colors.accentBlue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 9,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLegend(SmenaColors colors) {
    final seen = <String>{};
    final items = <Widget>[];
    for (final stepId in rotation.steps) {
      if (stepId == null || !seen.add(stepId)) continue;
      final tpl = store.templateById(stepId);
      if (tpl == null) continue;
      items.add(
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: Color(tpl.colorValue),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4),
            Text(
              tpl.shortLabel,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 12,
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      );
      if (items.length >= 3) break;
    }
    return Wrap(spacing: 10, runSpacing: 4, children: items);
  }
}

class _StepDot extends StatelessWidget {
  const _StepDot({required this.template, required this.colors});

  final ShiftTemplate? template;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    if (template == null) {
      return Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: colors.surfaceElevated,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: colors.divider,
            width: 0.7,
          ),
        ),
      );
    }
    final color = Color(template!.colorValue);
    return Tooltip(
      message: template!.name,
      child: Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }
}
