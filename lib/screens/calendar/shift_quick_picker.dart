import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/smena_l10n.dart';
import '../../models/models.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

/// Quick shift picker modal matching `inspo/Dropped Image (9).png`.
/// Displays templates grouped by job with circular colored icons and subtitles.
Future<ShiftTemplate?> showShiftQuickPicker(
  BuildContext context, {
  required SmenaStore store,
  required String dateKey,
  VoidCallback? onOpenTemplates,
}) {
  return showModalBottomSheet<ShiftTemplate>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (ctx) => ShiftQuickPicker(
      store: store,
      dateKey: dateKey,
      onOpenTemplates: onOpenTemplates,
    ),
  );
}

class ShiftQuickPicker extends StatelessWidget {
  const ShiftQuickPicker({
    super.key,
    required this.store,
    required this.dateKey,
    this.onOpenTemplates,
  });

  final SmenaStore store;
  final String dateKey;
  final VoidCallback? onOpenTemplates;

  void _assignTemplate(BuildContext context, ShiftTemplate tpl) {
    if (store.settings.hapticsAndClicksEnabled) {
      HapticFeedback.selectionClick();
      SystemSound.play(SystemSoundType.click);
    }
    store.addShiftEntry(
      ShiftEntry(
        id: '',
        dateKey: dateKey,
        templateId: tpl.id,
        jobId: tpl.jobId,
        createdAt: DateTime.now().toUtc(),
      ),
    );
    Navigator.of(context).pop(tpl);
  }

  void _showTemplateMenu(BuildContext context, ShiftTemplate tpl) {
    final colors = SmenaColors.of(context);
    final l10n = store.l10n;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.textMuted.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: Icon(Icons.add_circle_outline_rounded, color: colors.textPrimary),
                  title: Text(
                    l10n.isRu ? 'Назначить на ${l10n.formatShortDate(dateKey)}' : 'Assign to ${l10n.formatShortDate(dateKey)}',
                    style: TextStyle(color: colors.textPrimary, fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _assignTemplate(context, tpl);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.swap_horiz_rounded, color: colors.textPrimary),
                  title: Text(
                    l10n.isRu ? 'Заменить все смены дня' : 'Replace all shifts on this day',
                    style: TextStyle(color: colors.textPrimary),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    if (store.settings.hapticsAndClicksEnabled) {
                      HapticFeedback.selectionClick();
                    }
                    store.clearShiftsForDate(dateKey, recordUndo: true);
                    store.addShiftEntry(
                      ShiftEntry(
                        id: '',
                        dateKey: dateKey,
                        templateId: tpl.id,
                        jobId: tpl.jobId,
                        createdAt: DateTime.now().toUtc(),
                      ),
                      recordUndo: false,
                    );
                    Navigator.of(context).pop(tpl);
                  },
                ),
                if (onOpenTemplates != null)
                  ListTile(
                    leading: Icon(Icons.edit_outlined, color: colors.textPrimary),
                    title: Text(
                      l10n.isRu ? 'Настроить шаблоны смен' : 'Manage shift templates',
                      style: TextStyle(color: colors.textPrimary),
                    ),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      Navigator.of(context).pop();
                      onOpenTemplates!();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _subtitleForTemplate(ShiftTemplate tpl, SmenaL10n l10n) {
    final use24h = store.settings.use24HourFormat;
    if (tpl.isAllDay) return l10n.allDay;
    final range = tpl.formattedTimeRange(use24h, allDayLabel: l10n.allDay);
    final hours = l10n.shiftHoursSubtitle(tpl.grossMinutes, tpl.isAllDay);
    return '$range • $hours';
  }

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    final l10n = store.l10n;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF0A0A0B) : colors.background;
    final cardBg = isDark ? const Color(0xFF161618) : colors.surfaceCard;
    final dividerColor = isDark ? const Color(0xFF28282C) : colors.divider;

    final jobs = store.jobs;
    final activeTemplates = store.activeTemplates;

    // Group active templates by jobId
    final grouped = <String, List<ShiftTemplate>>{};
    for (final tpl in activeTemplates) {
      grouped.putIfAbsent(tpl.jobId, () => <ShiftTemplate>[]).add(tpl);
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (ctx, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: sheetBg,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(color: colors.glassBorder, width: 0.5),
            ),
          ),
          child: Column(
            children: [
              // Top header matching inspo/Dropped Image (9).png
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
                child: SizedBox(
                  height: 44,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: _CircleCloseButton(
                          onTap: () => Navigator.of(context).pop(),
                          isDark: isDark,
                          colors: colors,
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.isRu ? 'Смена' : 'Shift',
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          Text(
                            l10n.formatShortDate(dateKey),
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 12,
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    for (final job in jobs) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
                        child: Text(
                          job.name,
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isDark
                                ? const Color(0x18FFFFFF)
                                : colors.glassBorder,
                            width: 0.6,
                          ),
                        ),
                        child: Column(
                          children: [
                            for (var i = 0;
                                i < (grouped[job.id]?.length ?? 0);
                                i++) ...[
                              if (i > 0)
                                Padding(
                                  padding: const EdgeInsets.only(left: 16, right: 16),
                                  child: Divider(
                                    height: 0.6,
                                    thickness: 0.6,
                                    color: dividerColor,
                                  ),
                                ),
                              _ShiftPickerRow(
                                template: grouped[job.id]![i],
                                subtitle: _subtitleForTemplate(
                                  grouped[job.id]![i],
                                  l10n,
                                ),
                                colors: colors,
                                onTap: () => _assignTemplate(
                                  context,
                                  grouped[job.id]![i],
                                ),
                                onMenuTap: () => _showTemplateMenu(
                                  context,
                                  grouped[job.id]![i],
                                ),
                              ),
                            ],
                            if ((grouped[job.id]?.isNotEmpty ?? false))
                              Padding(
                                padding: const EdgeInsets.only(left: 16, right: 16),
                                child: Divider(
                                  height: 0.6,
                                  thickness: 0.6,
                                  color: dividerColor,
                                ),
                              ),
                            InkWell(
                              borderRadius: BorderRadius.vertical(
                                top: (grouped[job.id]?.isEmpty ?? true)
                                    ? const Radius.circular(20)
                                    : Radius.zero,
                                bottom: const Radius.circular(20),
                              ),
                              onTap: () {
                                Navigator.of(context).pop();
                                onOpenTemplates?.call();
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 15,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? Colors.white
                                            : colors.accentBlue,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        Icons.add_rounded,
                                        size: 20,
                                        color: isDark
                                            ? Colors.black
                                            : Colors.white,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Text(
                                      l10n.addShift,
                                      style: TextStyle(
                                        fontFamily: smenaFontFamily,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w500,
                                        color: colors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ShiftPickerRow extends StatelessWidget {
  const _ShiftPickerRow({
    required this.template,
    required this.subtitle,
    required this.colors,
    required this.onTap,
    required this.onMenuTap,
  });

  final ShiftTemplate template;
  final String subtitle;
  final SmenaColors colors;
  final VoidCallback onTap;
  final VoidCallback onMenuTap;

  @override
  Widget build(BuildContext context) {
    final badgeColor = Color(template.colorValue);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: badgeColor,
                shape: BoxShape.circle,
              ),
              child: Icon(
                SmenaIcons.iconFor(template.iconKey),
                size: 18,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    template.name,
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: colors.textPrimary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 13,
                      color: colors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onMenuTap,
              icon: Icon(
                Icons.pending_outlined,
                color: colors.textPrimary.withValues(alpha: 0.85),
                size: 24,
              ),
              visualDensity: VisualDensity.compact,
              tooltip: MaterialLocalizations.of(context).showMenuTooltip,
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleCloseButton extends StatelessWidget {
  const _CircleCloseButton({
    required this.onTap,
    required this.isDark,
    required this.colors,
  });

  final VoidCallback onTap;
  final bool isDark;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isDark ? const Color(0xFF1F1F22) : colors.surfaceElevated,
      shape: CircleBorder(
        side: BorderSide(color: colors.glassBorder, width: 0.6),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(
            Icons.close_rounded,
            color: colors.textPrimary,
            size: 22,
          ),
        ),
      ),
    );
  }
}
