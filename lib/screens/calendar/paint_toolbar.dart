import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/smena_l10n.dart';
import '../../models/models.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

/// Floating dark glass dock shown at the bottom when `store.isPaintMode` is true.
/// Offers shift template brushes, Eraser, Rotation Brush selector,
/// Replace/Add toggle, Undo/Redo, and Done pill.
class PaintToolbar extends StatelessWidget {
  const PaintToolbar({
    super.key,
    required this.store,
    this.onPrevMonth,
    this.onNextMonth,
  });

  final SmenaStore store;
  final VoidCallback? onPrevMonth;
  final VoidCallback? onNextMonth;

  void _haptic() {
    if (store.settings.hapticsAndClicksEnabled) {
      HapticFeedback.selectionClick();
    }
  }

  void _openRotationPicker(BuildContext context) {
    final colors = SmenaColors.of(context);
    final l10n = store.l10n;
    final rotations = store.rotations;
    if (rotations.isEmpty) return;

    showModalBottomSheet<RotationPattern>(
      context: context,
      backgroundColor: colors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.textMuted.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  l10n.segmentRotations,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  l10n.isRu
                      ? 'Выберите график, затем нажмите на любой день старта'
                      : 'Pick a rotation, then tap any start date on the calendar',
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 13,
                    color: colors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: rotations.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 0.5,
                    color: colors.divider,
                  ),
                  itemBuilder: (_, idx) {
                    final rot = rotations[idx];
                    final isSelected = store.selectedBrush?.isRotation == true &&
                        store.selectedBrush?.id == rot.id;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? colors.accentBlue
                              : colors.surfaceElevated,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.repeat_rounded,
                          size: 18,
                          color: isSelected ? Colors.white : colors.textPrimary,
                        ),
                      ),
                      title: Text(
                        rot.name,
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        '${rot.cycleLength} ${l10n.cycleDays}${rot.description.isNotEmpty ? ' • ${rot.description}' : ''}',
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 12,
                          color: colors.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: isSelected
                          ? Icon(Icons.check_rounded, color: colors.accentBlue)
                          : null,
                      onTap: () => Navigator.of(ctx).pop(rot),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ).then((picked) {
      if (picked != null) {
        _haptic();
        store.setPaintBrush(PaintBrush.rotation(picked.id));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    final l10n = store.l10n;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBrush = store.selectedBrush;
    final templates = store.activeTemplates;
    final activeRotation = activeBrush?.isRotation == true && activeBrush?.id != null
        ? store.rotationById(activeBrush!.id!)
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
          child: Container(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xD918181B)
                  : Colors.white.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(26),
              border: Border.all(
                color: isDark ? const Color(0x30FFFFFF) : colors.glassBorder,
                width: 0.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.14),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top controls: [Replace/Add]   [Undo][Redo] [Done]
                Row(
                  children: [
                    // Replace / Add segmented pill (left-aligned, scales cleanly on narrow widths / large fonts)
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF28282C)
                                  : colors.surfaceElevated,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _ModeChip(
                                  label: l10n.replaceMode,
                                  selected: store.paintReplaceMode,
                                  colors: colors,
                                  isDark: isDark,
                                  onTap: () {
                                    _haptic();
                                    store.setPaintReplaceMode(true);
                                  },
                                ),
                                _ModeChip(
                                  label: l10n.addMode,
                                  selected: !store.paintReplaceMode,
                                  colors: colors,
                                  isDark: isDark,
                                  onTap: () {
                                    _haptic();
                                    store.setPaintReplaceMode(false);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _MiniIconButton(
                      icon: Icons.undo_rounded,
                      enabled: store.canUndo,
                      colors: colors,
                      tooltip: l10n.undo,
                      onTap: () {
                        _haptic();
                        store.undo();
                      },
                    ),
                    const SizedBox(width: 2),
                    _MiniIconButton(
                      icon: Icons.redo_rounded,
                      enabled: store.canRedo,
                      colors: colors,
                      tooltip: l10n.redo,
                      onTap: () {
                        _haptic();
                        store.redo();
                      },
                    ),
                    const SizedBox(width: 6),
                    // Done pill button
                    Material(
                      color: colors.accentBlue,
                      shape: const StadiumBorder(),
                      child: InkWell(
                        customBorder: const StadiumBorder(),
                        onTap: () {
                          _haptic();
                          store.exitPaintMode();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 7,
                          ),
                          child: Text(
                            l10n.done,
                            style: const TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Bottom scrollable brush chips
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (final tpl in templates) ...[
                        _TemplateBrushChip(
                          template: tpl,
                          selected: activeBrush?.isTemplate == true &&
                              activeBrush?.id == tpl.id,
                          colors: colors,
                          isDark: isDark,
                          onTap: () {
                            _haptic();
                            store.setPaintBrush(PaintBrush.template(tpl.id));
                          },
                        ),
                        const SizedBox(width: 8),
                      ],
                      _UtilityBrushChip(
                        icon: Icons.cleaning_services_rounded,
                        label: l10n.eraser,
                        selected: activeBrush?.isEraser == true,
                        accentColor: colors.shiftDayRed,
                        colors: colors,
                        isDark: isDark,
                        onTap: () {
                          _haptic();
                          store.setPaintBrush(const PaintBrush.eraser());
                        },
                      ),
                      const SizedBox(width: 8),
                      _UtilityBrushChip(
                        icon: Icons.repeat_rounded,
                        label: activeRotation != null
                            ? activeRotation.name
                            : l10n.segmentRotations,
                        trailingIcon: Icons.expand_more_rounded,
                        selected: activeBrush?.isRotation == true,
                        accentColor: colors.accentBlue,
                        colors: colors,
                        isDark: isDark,
                        onTap: () => _openRotationPicker(context),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.selected,
    required this.colors,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final SmenaColors colors;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? const Color(0xFF424248) : Colors.white)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            fontFamily: smenaFontFamily,
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? colors.textPrimary : colors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _MiniIconButton extends StatelessWidget {
  const _MiniIconButton({
    required this.icon,
    required this.enabled,
    required this.colors,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final bool enabled;
  final SmenaColors colors;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: enabled ? onTap : null,
          child: SizedBox(
            width: 30,
            height: 30,
            child: Center(
              child: Icon(
                icon,
                size: 19,
                color: enabled
                    ? colors.textPrimary
                    : colors.textMuted.withValues(alpha: 0.4),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TemplateBrushChip extends StatelessWidget {
  const _TemplateBrushChip({
    required this.template,
    required this.selected,
    required this.colors,
    required this.isDark,
    required this.onTap,
  });

  final ShiftTemplate template;
  final bool selected;
  final SmenaColors colors;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final badgeColor = Color(template.colorValue);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
        decoration: BoxDecoration(
          color: selected
              ? badgeColor.withValues(alpha: isDark ? 0.28 : 0.16)
              : (isDark ? const Color(0xFF26262A) : colors.surfaceElevated),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? Colors.white : colors.glassBorder,
            width: selected ? 1.8 : 0.6,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: badgeColor,
                shape: BoxShape.circle,
              ),
              child: Icon(
                SmenaIcons.iconFor(template.iconKey),
                size: 16,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 7),
            Text(
              template.shortLabel,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UtilityBrushChip extends StatelessWidget {
  const _UtilityBrushChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accentColor,
    required this.colors,
    required this.isDark,
    required this.onTap,
    this.trailingIcon,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color accentColor;
  final SmenaColors colors;
  final bool isDark;
  final VoidCallback onTap;
  final IconData? trailingIcon;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? accentColor.withValues(alpha: isDark ? 0.3 : 0.16)
              : (isDark ? const Color(0xFF26262A) : colors.surfaceElevated),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? Colors.white : colors.glassBorder,
            width: selected ? 1.8 : 0.6,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : accentColor,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: colors.textPrimary,
              ),
            ),
            if (trailingIcon != null) ...[
              const SizedBox(width: 2),
              Icon(trailingIcon, size: 16, color: colors.textSecondary),
            ],
          ],
        ),
      ),
    );
  }
}

/// Compact horizon picker shown when tapping a day with the Rotation Brush active.
Future<void> showRotationHorizonPicker(
  BuildContext context, {
  required SmenaStore store,
  required RotationPattern pattern,
  required String startDateKey,
}) async {
  final colors = SmenaColors.of(context);
  final l10n = store.l10n;
  final startDt = DateKeyUtils.parseDateKey(startDateKey);

  final options = <(String, String)>[
    (
      l10n.isRu ? 'Конец месяца' : 'End of month',
      DateKeyUtils.monthEndKey(startDt.year, startDt.month),
    ),
    (l10n.isRu ? '3 месяца' : '3 months', DateKeyUtils.addMonths(startDateKey, 3)),
    (l10n.isRu ? '6 месяцев' : '6 months', DateKeyUtils.addMonths(startDateKey, 6)),
    (l10n.isRu ? '1 год' : '1 year', DateKeyUtils.addMonths(startDateKey, 12)),
    (l10n.isRu ? '2 года' : '2 years', DateKeyUtils.addMonths(startDateKey, 24)),
  ];

  final pickedEndKey = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: colors.surfaceCard,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.textMuted.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              pattern.name,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
            Text(
              l10n.isRu
                  ? 'Заполнить начиная с ${l10n.formatShortDate(startDateKey)} до:'
                  : 'Fill from ${l10n.formatShortDate(startDateKey)} until:',
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 13,
                color: colors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final opt in options)
                  ActionChip(
                    backgroundColor: colors.surfaceElevated,
                    side: BorderSide(color: colors.glassBorder, width: 0.6),
                    label: Text(
                      opt.$1,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        color: colors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(opt.$2),
                  ),
                ActionChip(
                  backgroundColor: colors.accentBlue.withValues(alpha: 0.18),
                  side: BorderSide(color: colors.accentBlue, width: 0.8),
                  label: Text(
                    l10n.isRu ? 'Своя дата...' : 'Custom date...',
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      color: colors.accentBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: DateTime(
                        startDt.year,
                        startDt.month,
                        startDt.day,
                      ).add(const Duration(days: 30)),
                      firstDate: DateTime(
                        startDt.year,
                        startDt.month,
                        startDt.day,
                      ),
                      lastDate: DateTime(startDt.year + 5),
                    );
                    if (picked != null && ctx.mounted) {
                      Navigator.of(ctx).pop(DateKeyUtils.toDateKey(picked));
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  if (pickedEndKey == null) return;
  if (store.settings.hapticsAndClicksEnabled) {
    HapticFeedback.mediumImpact();
  }
  final count = store.applyRotation(
    pattern,
    startDateKey,
    pickedEndKey,
    replaceExisting: store.paintReplaceMode,
  );
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          l10n.isRu
              ? 'Добавлено смен: $count (${pattern.name})'
              : 'Added $count shifts (${pattern.name})',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}
