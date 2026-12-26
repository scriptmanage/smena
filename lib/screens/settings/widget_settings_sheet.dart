import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/smena_l10n.dart';
import '../../services/widget_sync_service.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

Future<void> showWidgetSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const WidgetSettingsSheet(),
  );
}

class WidgetSettingsSheet extends StatefulWidget {
  const WidgetSettingsSheet({super.key});

  @override
  State<WidgetSettingsSheet> createState() => _WidgetSettingsSheetState();
}

class _WidgetSettingsSheetState extends State<WidgetSettingsSheet> {
  int _weekOffset = 0;
  bool _updating = false;

  static Color _contrastTextFor(Color bg) {
    final luminance = bg.computeLuminance();
    return luminance > 0.52 ? const Color(0xFF141418) : Colors.white;
  }

  List<_WidgetPillItem> _itemsForDate(
    SmenaStore store,
    String dateKey,
    bool showShared,
  ) {
    final items = <_WidgetPillItem>[];
    final shifts = store.shiftsForDate(dateKey, onlyVisibleJobs: true).toList();
    shifts.sort((a, b) {
      final tplA = store.templateById(a.templateId);
      final tplB = store.templateById(b.templateId);
      final allDayA =
          a.customStartMinutes == null && (tplA?.isAllDay ?? true);
      final allDayB =
          b.customStartMinutes == null && (tplB?.isAllDay ?? true);
      if (allDayA != allDayB) return allDayA ? -1 : 1;
      final startA = a.customStartMinutes ?? tplA?.startMinutes ?? 0;
      final startB = b.customStartMinutes ?? tplB?.startMinutes ?? 0;
      return startA.compareTo(startB);
    });

    for (final shift in shifts) {
      final tpl = store.templateById(shift.templateId);
      if (tpl == null) continue;
      final label =
          tpl.shortLabel.trim().isNotEmpty ? tpl.shortLabel.trim() : tpl.name;
      items.add(
        _WidgetPillItem(
          label: label,
          color: Color(tpl.colorValue),
        ),
      );
    }

    if (showShared) {
      for (final pair in store.sharedEntriesForDate(dateKey)) {
        final label = pair.entry.label.trim().isNotEmpty
            ? pair.entry.label.trim()
            : pair.schedule.ownerName;
        items.add(
          _WidgetPillItem(
            label: label,
            color: Color(pair.entry.colorValue),
          ),
        );
      }
    }
    return items;
  }

  Future<void> _refreshWidgets(SmenaStore store) async {
    if (store.settings.hapticsAndClicksEnabled) {
      HapticFeedback.lightImpact();
    }
    setState(() => _updating = true);
    final l10n = store.l10n;
    final ok = await WidgetSyncService.pushToNativeWidgets(store);
    if (!mounted) return;
    setState(() => _updating = false);
    final msg = ok
        ? (l10n.isRu ? 'Виджеты обновлены' : 'Widgets updated')
        : (!kIsWeb && (Platform.isAndroid || Platform.isIOS))
            ? (l10n.isRu
                ? 'Данные отправлены виджетам'
                : 'Widget snapshot queued')
            : (l10n.isRu
                ? 'На этой платформе виджеты недоступны (работает на Android / iOS)'
                : 'Home screen widgets are available on Android / iOS');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final settings = store.settings;
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    final today = DateKeyUtils.todayKey();
    final weekStart = DateKeyUtils.addDays(
      DateKeyUtils.weekStartKey(today, settings.firstDayOfWeek),
      _weekOffset * 7,
    );

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.90,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: colors.glassBorder, width: 0.6)),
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
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.isRu
                        ? 'Виджеты на рабочий стол'
                        : 'Home screen widgets',
                    style: Theme.of(context).textTheme.titleLarge,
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
              padding: EdgeInsets.fromLTRB(20, 8, 20, bottomPad + 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Preview stage with subtle wallpaper gradient matching screenshot vibe
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF7B3B8D),
                          Color(0xFF5D2D74),
                          Color(0xFF3E235E),
                        ],
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l10n.isRu
                                  ? 'Неделя (4×2)'
                                  : 'Week Widget (4×2)',
                              style: TextStyle(
                                fontFamily: smenaFontFamily,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                            if (_weekOffset != 0)
                              GestureDetector(
                                onTap: () => setState(() => _weekOffset = 0),
                                child: Text(
                                  l10n.today,
                                  style: const TextStyle(
                                    fontFamily: smenaFontFamily,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Hero 7-day Week Widget preview matching media_1798267574067_2cce3586.jpg
                        _WeekWidgetPreview(
                          weekStartKey: weekStart,
                          todayKey: today,
                          opacity: settings.widgetBackgroundOpacity,
                          itemsBuilder: (dk) => _itemsForDate(
                            store,
                            dk,
                            settings.widgetShowSharedSchedules,
                          ),
                          onPrev: () => setState(() => _weekOffset--),
                          onNext: () => setState(() => _weekOffset++),
                          showPrev: _weekOffset != 0,
                        ),
                        const SizedBox(height: 12),
                        // Compact previews row: Small (2x2) + Month (4x4)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 4,
                              child: _SmallWidgetPreview(
                                todayKey: today,
                                opacity: settings.widgetBackgroundOpacity,
                                l10n: l10n,
                                itemsBuilder: (dk) => _itemsForDate(
                                  store,
                                  dk,
                                  settings.widgetShowSharedSchedules,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 6,
                              child: _MonthWidgetPreview(
                                todayKey: today,
                                firstDayOfWeek: settings.firstDayOfWeek,
                                opacity: settings.widgetBackgroundOpacity,
                                l10n: l10n,
                                itemsBuilder: (dk) => _itemsForDate(
                                  store,
                                  dk,
                                  settings.widgetShowSharedSchedules,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Controls card
                  Container(
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: colors.glassBorder, width: 0.5),
                    ),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
                          child: Row(
                            children: [
                              Container(
                                width: 30,
                                height: 30,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF00BCD4)
                                      .withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.people_alt_rounded,
                                  size: 16,
                                  color: Color(0xFF00BCD4),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  l10n.isRu
                                      ? 'Показывать смены друзей в виджете'
                                      : 'Show shared schedules in widget',
                                  style: TextStyle(
                                    fontFamily: smenaFontFamily,
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w500,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                              Switch.adaptive(
                                value: settings.widgetShowSharedSchedules,
                                activeTrackColor: colors.accentBlue,
                                onChanged: (v) {
                                  store.updateSettings(
                                    settings.copyWith(
                                      widgetShowSharedSchedules: v,
                                    ),
                                  );
                                  WidgetSyncService.pushToNativeWidgets(store);
                                },
                              ),
                            ],
                          ),
                        ),
                        Divider(
                          height: 0.5,
                          thickness: 0.5,
                          indent: 56,
                          color: colors.divider,
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    l10n.isRu
                                        ? 'Прозрачность фона'
                                        : 'Background opacity',
                                    style: TextStyle(
                                      fontFamily: smenaFontFamily,
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w500,
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '${(settings.widgetBackgroundOpacity * 100).round()}%',
                                    style: TextStyle(
                                      fontFamily: smenaFontFamily,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: colors.accentBlue,
                                    ),
                                  ),
                                ],
                              ),
                              Slider(
                                value: settings.widgetBackgroundOpacity
                                    .clamp(0.60, 1.0),
                                min: 0.60,
                                max: 1.00,
                                divisions: 8,
                                activeColor: colors.accentBlue,
                                onChanged: (v) => store.updateSettings(
                                  settings.copyWith(
                                    widgetBackgroundOpacity: v,
                                  ),
                                ),
                                onChangeEnd: (_) =>
                                    WidgetSyncService.pushToNativeWidgets(store),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.accentBlue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _updating ? null : () => _refreshWidgets(store),
                    icon: _updating
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.refresh_rounded, size: 20),
                    label: Text(
                      l10n.isRu
                          ? 'Обновить виджеты сейчас'
                          : 'Refresh widgets now',
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Setup instructions card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: colors.glassBorder, width: 0.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.isRu
                              ? 'Как добавить на рабочий стол'
                              : 'How to add to home screen',
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _InstructionLine(
                          icon: Icons.android_rounded,
                          text: l10n.isRu
                              ? 'Android: зажмите пустое место на экране → Виджеты → Smena (Неделя 4×2, Компакт 2×2 или Месяц 4×4).'
                              : 'Android: long-press home screen → Widgets → Smena (Week 4×2, Compact 2×2, or Month 4×4).',
                          colors: colors,
                        ),
                        const SizedBox(height: 6),
                        _InstructionLine(
                          icon: Icons.phone_iphone_rounded,
                          text: l10n.isRu
                              ? 'iOS: зажмите экран → «+» в углу → найдите Smena и выберите размер виджета.'
                              : 'iOS: long-press home screen → tap "+" → search Smena and choose widget size.',
                          colors: colors,
                        ),
                      ],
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
}

class _WidgetPillItem {
  const _WidgetPillItem({required this.label, required this.color});

  final String label;
  final Color color;
}

class _WeekWidgetPreview extends StatelessWidget {
  const _WeekWidgetPreview({
    required this.weekStartKey,
    required this.todayKey,
    required this.opacity,
    required this.itemsBuilder,
    required this.onPrev,
    required this.onNext,
    required this.showPrev,
  });

  final String weekStartKey;
  final String todayKey;
  final double opacity;
  final List<_WidgetPillItem> Function(String dateKey) itemsBuilder;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final bool showPrev;

  @override
  Widget build(BuildContext context) {
    final bgBase = const Color(0xFF26212E).withValues(alpha: opacity);
    final weekendBase = const Color(0xFF1B1822).withValues(alpha: opacity);

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Container(
        height: 150,
        decoration: BoxDecoration(
          color: bgBase,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.08),
            width: 0.6,
          ),
        ),
        child: Stack(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: List.generate(7, (i) {
                final dk = DateKeyUtils.addDays(weekStartKey, i);
                final dt = DateKeyUtils.parseDateKey(dk);
                final isWeekend =
                    dt.weekday == DateTime.saturday || dt.weekday == DateTime.sunday;
                final isToday = dk == todayKey;
                final items = itemsBuilder(dk);

                return Expanded(
                  child: Container(
                    color: isWeekend ? weekendBase : Colors.transparent,
                    padding: const EdgeInsets.fromLTRB(1.5, 10, 1.5, 8),
                    child: Column(
                      children: [
                        // Day number (solid white capsule pill for today!)
                        Container(
                          padding: isToday
                              ? const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 2,
                                )
                              : const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                          decoration: isToday
                              ? BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                )
                              : null,
                          child: Text(
                            '${dt.day}',
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              height: 1.1,
                              color: isToday
                                  ? const Color(0xFF111111)
                                  : Colors.white,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        // Stacked colored shift pills (up to 4)
                        ...items.take(4).map((item) {
                          final textColor =
                              _WidgetSettingsSheetState._contrastTextFor(
                            item.color,
                          );
                          return Container(
                            width: double.infinity,
                            height: 19,
                            margin: const EdgeInsets.only(bottom: 2.5),
                            padding: const EdgeInsets.symmetric(horizontal: 2.5),
                            decoration: BoxDecoration(
                              color: item.color,
                              borderRadius: BorderRadius.circular(5.5),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              item.label,
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.clip,
                              style: TextStyle(
                                fontFamily: smenaFontFamily,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                height: 1.0,
                                letterSpacing: -0.2,
                                color: textColor,
                              ),
                            ),
                          );
                        }),
                        if (items.length > 4)
                          Text(
                            '+${items.length - 4}',
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 9,
                              fontWeight: FontWeight.w600,
                              color: Colors.white.withValues(alpha: 0.65),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }),
            ),
            // Prev chevron (when scrolled off current week)
            if (showPrev)
              Positioned(
                left: 6,
                bottom: 4,
                child: GestureDetector(
                  onTap: onPrev,
                  behavior: HitTestBehavior.opaque,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.chevron_left_rounded,
                      size: 22,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ),
            // Next chevron matching screenshot bottom-right
            Positioned(
              right: 6,
              bottom: 4,
              child: GestureDetector(
                onTap: onNext,
                behavior: HitTestBehavior.opaque,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 22,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SmallWidgetPreview extends StatelessWidget {
  const _SmallWidgetPreview({
    required this.todayKey,
    required this.opacity,
    required this.l10n,
    required this.itemsBuilder,
  });

  final String todayKey;
  final double opacity;
  final SmenaL10n l10n;
  final List<_WidgetPillItem> Function(String dateKey) itemsBuilder;

  @override
  Widget build(BuildContext context) {
    final bg = const Color(0xFF26212E).withValues(alpha: opacity);
    return Container(
      height: 112,
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.6,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.isRu ? '2×2' : '2×2',
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
              Text(
                l10n.today,
                style: const TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(4, (i) {
                final dk = DateKeyUtils.addDays(todayKey, i);
                final dt = DateKeyUtils.parseDateKey(dk);
                final items = itemsBuilder(dk);
                final first = items.isNotEmpty ? items.first : null;
                return Row(
                  children: [
                    Container(
                      width: 22,
                      alignment: Alignment.center,
                      decoration: i == 0
                          ? BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(6),
                            )
                          : null,
                      child: Text(
                        '${dt.day}',
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: i == 0 ? const Color(0xFF111111) : Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: first != null
                          ? Container(
                              height: 14,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                color: first.color,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              alignment: Alignment.centerLeft,
                              child: Text(
                                first.label,
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w700,
                                  color: _WidgetSettingsSheetState
                                      ._contrastTextFor(first.color),
                                ),
                              ),
                            )
                          : Container(
                              height: 2,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(1),
                              ),
                            ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthWidgetPreview extends StatelessWidget {
  const _MonthWidgetPreview({
    required this.todayKey,
    required this.firstDayOfWeek,
    required this.opacity,
    required this.l10n,
    required this.itemsBuilder,
  });

  final String todayKey;
  final int firstDayOfWeek;
  final double opacity;
  final SmenaL10n l10n;
  final List<_WidgetPillItem> Function(String dateKey) itemsBuilder;

  @override
  Widget build(BuildContext context) {
    final bg = const Color(0xFF26212E).withValues(alpha: opacity);
    final dt = DateKeyUtils.parseDateKey(todayKey);
    final startKey = DateKeyUtils.monthStartKey(dt.year, dt.month);
    final gridStart = DateKeyUtils.weekStartKey(startKey, firstDayOfWeek);

    return Container(
      height: 112,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.08),
          width: 0.6,
        ),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                l10n.formatMonthYear(dt.year, dt.month),
                style: const TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              Text(
                '4×4',
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: Column(
              children: List.generate(5, (r) {
                return Expanded(
                  child: Row(
                    children: List.generate(7, (c) {
                      final dk = DateKeyUtils.addDays(gridStart, r * 7 + c);
                      final d = DateKeyUtils.parseDateKey(dk);
                      final inMonth = d.month == dt.month;
                      final isToday = dk == todayKey;
                      final items = itemsBuilder(dk);

                      return Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: isToday
                                  ? const EdgeInsets.symmetric(horizontal: 4)
                                  : null,
                              decoration: isToday
                                  ? BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(4),
                                    )
                                  : null,
                              child: Text(
                                '${d.day}',
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 7.5,
                                  fontWeight: isToday
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isToday
                                      ? const Color(0xFF111111)
                                      : inMonth
                                          ? Colors.white
                                          : Colors.white.withValues(alpha: 0.28),
                                ),
                              ),
                            ),
                            if (items.isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(top: 1),
                                width: 14,
                                height: 3,
                                decoration: BoxDecoration(
                                  color: items.first.color,
                                  borderRadius: BorderRadius.circular(1.5),
                                ),
                              )
                            else
                              const SizedBox(height: 4),
                          ],
                        ),
                      );
                    }),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _InstructionLine extends StatelessWidget {
  const _InstructionLine({
    required this.icon,
    required this.text,
    required this.colors,
  });

  final IconData icon;
  final String text;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: colors.accentBlue),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontFamily: smenaFontFamily,
              fontSize: 12.5,
              height: 1.38,
              color: colors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
