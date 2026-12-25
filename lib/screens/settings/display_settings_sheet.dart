import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/app_settings.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

Future<void> showDisplaySettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const DisplaySettingsSheet(),
  );
}

class DisplaySettingsSheet extends StatelessWidget {
  const DisplaySettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final settings = store.settings;
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: colors.glassBorder, width: 0.6)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 10, 20, bottomPad + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.textMuted.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.isRu ? 'Настройки отображения' : 'Display settings',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: colors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Mini live preview card
            _MiniCalendarPreview(settings: settings, colors: colors, l10nIsRu: l10n.isRu),
            const SizedBox(height: 18),

            // Toggle group
            _SheetGroup(
              colors: colors,
              children: [
                _SwitchTile(
                  icon: Icons.summarize_rounded,
                  iconColor: colors.accentBlue,
                  title: l10n.showMonthStatsStrip,
                  value: settings.showMonthStatsStrip,
                  onChanged: (v) => store.updateSettings(
                    settings.copyWith(showMonthStatsStrip: v),
                  ),
                ),
                Divider(color: colors.divider, indent: 52),
                _SwitchTile(
                  icon: Icons.tag_rounded,
                  iconColor: colors.shiftNightBlue,
                  title: l10n.showWeekNumbers,
                  value: settings.showWeekNumbers,
                  onChanged: (v) => store.updateSettings(
                    settings.copyWith(showWeekNumbers: v),
                  ),
                ),
                Divider(color: colors.divider, indent: 52),
                _SwitchTile(
                  icon: Icons.circle,
                  iconColor: const Color(0xFF34C759),
                  title: l10n.showEventDots,
                  value: settings.showEventDots,
                  onChanged: (v) => store.updateSettings(
                    settings.copyWith(showEventDots: v),
                  ),
                ),
                Divider(color: colors.divider, indent: 52),
                _SwitchTile(
                  icon: Icons.celebration_rounded,
                  iconColor: colors.shiftVacationAmber,
                  title: l10n.showHolidayMarkers,
                  value: settings.showHolidayMarkers,
                  onChanged: (v) => store.updateSettings(
                    settings.copyWith(showHolidayMarkers: v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // First day of week
            _SectionCaption(label: l10n.firstDayOfWeek, colors: colors),
            const SizedBox(height: 8),
            _SegmentedChoice<int>(
              colors: colors,
              value: settings.firstDayOfWeek,
              items: [
                (DateTime.monday, l10n.weekdayShort(DateTime.monday)),
                (DateTime.saturday, l10n.weekdayShort(DateTime.saturday)),
                (DateTime.sunday, l10n.weekdayShort(DateTime.sunday)),
              ],
              onSelected: store.setFirstDayOfWeek,
            ),
            const SizedBox(height: 16),

            // Time format
            _SectionCaption(
              label: l10n.isRu ? 'Формат времени' : 'Time format',
              colors: colors,
            ),
            const SizedBox(height: 8),
            _SegmentedChoice<bool>(
              colors: colors,
              value: settings.use24HourFormat,
              items: [
                (true, l10n.isRu ? '24 ч (19:30)' : '24h (19:30)'),
                (false, l10n.isRu ? '12 ч (7:30 PM)' : '12h (7:30 PM)'),
              ],
              onSelected: (use24) => store.updateSettings(
                settings.copyWith(use24HourFormat: use24),
              ),
            ),
            const SizedBox(height: 16),

            // Theme mode
            _SectionCaption(label: l10n.theme, colors: colors),
            const SizedBox(height: 8),
            _SegmentedChoice<AppThemeMode>(
              colors: colors,
              value: settings.themeMode,
              items: [
                (AppThemeMode.auto, l10n.themeAuto),
                (AppThemeMode.oledDark, l10n.isRu ? 'OLED' : 'OLED'),
                (AppThemeMode.light, l10n.themeLight),
              ],
              onSelected: store.setThemeMode,
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniCalendarPreview extends StatelessWidget {
  const _MiniCalendarPreview({
    required this.settings,
    required this.colors,
    required this.l10nIsRu,
  });

  final AppSettings settings;
  final SmenaColors colors;
  final bool l10nIsRu;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.glassBorder, width: 0.6),
      ),
      child: Column(
        children: [
          if (settings.showMonthStatsStrip) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: colors.surfaceCard,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    l10nIsRu ? '14 смен • 168 ч' : '14 shifts • 168 h',
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                  Text(
                    settings.use24HourFormat ? '08:00–20:00' : '8:00 AM–8:00 PM',
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 11,
                      color: colors.accentBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              if (settings.showWeekNumbers)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    l10nIsRu ? 'Н52' : 'W52',
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: colors.textMuted,
                    ),
                  ),
                ),
              _PreviewDay(
                day: 21,
                label: l10nIsRu ? 'День' : 'Day',
                pillColor: colors.shiftDayRed,
                showDot: settings.showEventDots,
                showHoliday: false,
                colors: colors,
              ),
              _PreviewDay(
                day: 22,
                label: l10nIsRu ? 'День' : 'Day',
                pillColor: colors.shiftDayRed,
                showDot: false,
                showHoliday: false,
                colors: colors,
              ),
              _PreviewDay(
                day: 23,
                label: null,
                pillColor: Colors.transparent,
                showDot: settings.showEventDots,
                showHoliday: settings.showHolidayMarkers,
                colors: colors,
              ),
              _PreviewDay(
                day: 24,
                label: l10nIsRu ? 'Ночь' : 'Night',
                pillColor: colors.shiftNightBlue,
                showDot: false,
                showHoliday: false,
                colors: colors,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PreviewDay extends StatelessWidget {
  const _PreviewDay({
    required this.day,
    required this.label,
    required this.pillColor,
    required this.showDot,
    required this.showHoliday,
    required this.colors,
  });

  final int day;
  final String? label;
  final Color pillColor;
  final bool showDot;
  final bool showHoliday;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$day',
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: showHoliday
                        ? colors.shiftVacationAmber
                        : colors.textPrimary,
                  ),
                ),
                if (showHoliday) ...[
                  const SizedBox(width: 2),
                  Container(
                    width: 4,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.shiftVacationAmber,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 3),
            if (label != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 2),
                decoration: BoxDecoration(
                  color: pillColor,
                  borderRadius: BorderRadius.circular(4),
                ),
                alignment: Alignment.center,
                child: Text(
                  label!,
                  style: const TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              )
            else
              const SizedBox(height: 15),
            const SizedBox(height: 3),
            if (showDot)
              Container(
                width: 4.5,
                height: 4.5,
                decoration: const BoxDecoration(
                  color: Color(0xFF34C759),
                  shape: BoxShape.circle,
                ),
              )
            else
              const SizedBox(height: 4.5),
          ],
        ),
      ),
    );
  }
}

class _SheetGroup extends StatelessWidget {
  const _SheetGroup({required this.colors, required this.children});

  final SmenaColors colors;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceElevated.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.glassBorder, width: 0.5),
      ),
      child: Column(children: children),
    );
  }
}

class _SwitchTile extends StatelessWidget {
  const _SwitchTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: colors.textPrimary,
              ),
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeTrackColor: colors.accentBlue,
          ),
        ],
      ),
    );
  }
}

class _SectionCaption extends StatelessWidget {
  const _SectionCaption({required this.label, required this.colors});

  final String label;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label,
        style: TextStyle(
          fontFamily: smenaFontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: colors.textSecondary,
        ),
      ),
    );
  }
}

class _SegmentedChoice<T> extends StatelessWidget {
  const _SegmentedChoice({
    required this.colors,
    required this.value,
    required this.items,
    required this.onSelected,
  });

  final SmenaColors colors;
  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceElevated.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.glassBorder, width: 0.5),
      ),
      child: Row(
        children: items.map((item) {
          final selected = item.$1 == value;
          return Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelected(item.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: selected ? colors.accentBlue : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Text(
                  item.$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? Colors.white : colors.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
