import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/smena_l10n.dart';
import '../theme/smena_theme.dart';

class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.l10n,
    this.enableHaptics = true,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final SmenaL10n l10n;
  final bool enableHaptics;

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final bottomMargin = math.max(12.0, bottomInset + 4.0);
    final activeDay = DateTime.now().day;

    final items = <_NavItemData>[
      _NavItemData(
        label: l10n.tabCalendar,
        iconBuilder: (selected, color, bgColor) => _TodayCalendarIcon(
          day: activeDay,
          selected: selected,
          foregroundColor: color,
          badgeBgColor: bgColor,
        ),
      ),
      _NavItemData(
        label: l10n.tabReports,
        iconBuilder: (selected, color, _) => Icon(
          Icons.bar_chart_rounded,
          size: 24,
          color: color,
        ),
      ),
      _NavItemData(
        label: l10n.tabShare,
        iconBuilder: (selected, color, _) => Icon(
          Icons.people_alt_rounded,
          size: 23,
          color: color,
        ),
      ),
      _NavItemData(
        label: l10n.tabShifts,
        iconBuilder: (selected, color, bgColor) => _ShiftCardNavIcon(
          selected: selected,
          foregroundColor: color,
          badgeBgColor: bgColor,
        ),
      ),
      _NavItemData(
        label: l10n.tabMore,
        iconBuilder: (selected, color, _) => Icon(
          Icons.pending_rounded,
          size: 24,
          color: color,
        ),
      ),
    ];

    final capsuleBg = isDark
        ? const Color(0xD61C1C1F)
        : const Color(0xE0FFFFFF);
    final capsuleBorder = isDark
        ? const Color(0x2EFFFFFF)
        : const Color(0x1F000000);
    final pillFill = isDark
        ? const Color(0xFF333338).withValues(alpha: 0.90)
        : const Color(0xFF000000).withValues(alpha: 0.08);
    final pillBorder = isDark
        ? const Color(0x22FFFFFF)
        : const Color(0x12000000);
    final activeColor = colors.textPrimary;
    final inactiveColor = isDark
        ? const Color(0xFFD0D0D6)
        : const Color(0xFF55555C);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomMargin),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(34),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.14),
              blurRadius: 28,
              offset: const Offset(0, 12),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(34),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              height: 64,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: capsuleBg,
                borderRadius: BorderRadius.circular(34),
                border: Border.all(color: capsuleBorder, width: 0.8),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final tabWidth = constraints.maxWidth / items.length;
                  final clampedIndex = currentIndex.clamp(0, items.length - 1);

                  return Stack(
                    children: [
                      // Animated active capsule pill
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        left: clampedIndex * tabWidth,
                        top: 0,
                        bottom: 0,
                        width: tabWidth,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: pillFill,
                            borderRadius: BorderRadius.circular(29),
                            border: Border.all(color: pillBorder, width: 0.6),
                          ),
                        ),
                      ),
                      // Tab buttons
                      Row(
                        children: List.generate(items.length, (index) {
                          final selected = index == clampedIndex;
                          final item = items[index];
                          final fg = selected ? activeColor : inactiveColor;
                          final badgeBg = isDark
                              ? const Color(0xFF1C1C1F)
                              : const Color(0xFFFFFFFF);

                          return Expanded(
                            child: Semantics(
                              button: true,
                              selected: selected,
                              label: item.label,
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  if (index != currentIndex && enableHaptics) {
                                    HapticFeedback.selectionClick();
                                  }
                                  onTap(index);
                                },
                                child: SizedBox.expand(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      AnimatedScale(
                                        scale: selected ? 1.04 : 1.0,
                                        duration:
                                            const Duration(milliseconds: 200),
                                        curve: Curves.easeOutCubic,
                                        child: SizedBox(
                                          height: 25,
                                          width: 28,
                                          child: Center(
                                            child: item.iconBuilder(
                                              selected,
                                              fg,
                                              badgeBg,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 2,
                                        ),
                                        child: Text(
                                          item.label,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontFamily: smenaFontFamily,
                                            fontSize: 10,
                                            fontWeight: selected
                                                ? FontWeight.w600
                                                : FontWeight.w400,
                                            letterSpacing: -0.1,
                                            height: 1.1,
                                            color: fg,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItemData {
  const _NavItemData({required this.label, required this.iconBuilder});

  final String label;
  final Widget Function(bool selected, Color color, Color badgeBg) iconBuilder;
}

class _TodayCalendarIcon extends StatelessWidget {
  const _TodayCalendarIcon({
    required this.day,
    required this.selected,
    required this.foregroundColor,
    required this.badgeBgColor,
  });

  final int day;
  final bool selected;
  final Color foregroundColor;
  final Color badgeBgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 21,
      height: 21,
      decoration: BoxDecoration(
        color: foregroundColor,
        borderRadius: BorderRadius.circular(5.5),
      ),
      alignment: Alignment.center,
      child: Text(
        '$day',
        style: TextStyle(
          fontFamily: smenaFontFamily,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          height: 1.0,
          letterSpacing: -0.4,
          color: badgeBgColor,
        ),
      ),
    );
  }
}

class _ShiftCardNavIcon extends StatelessWidget {
  const _ShiftCardNavIcon({
    required this.selected,
    required this.foregroundColor,
    required this.badgeBgColor,
  });

  final bool selected;
  final Color foregroundColor;
  final Color badgeBgColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 19,
      height: 22,
      decoration: BoxDecoration(
        color: foregroundColor,
        borderRadius: BorderRadius.circular(4.5),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3.5),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: badgeBgColor,
                shape: BoxShape.circle,
              ),
            ),
          ),
          Column(
            children: [
              Container(
                height: 2.2,
                decoration: BoxDecoration(
                  color: badgeBgColor,
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
              const SizedBox(height: 2.2),
              Container(
                height: 2.2,
                decoration: BoxDecoration(
                  color: badgeBgColor,
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
