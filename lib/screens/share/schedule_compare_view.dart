import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/smena_l10n.dart';
import '../../models/shared_schedule.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

class ScheduleCompareView extends StatefulWidget {
  const ScheduleCompareView({super.key});

  @override
  State<ScheduleCompareView> createState() => _ScheduleCompareViewState();
}

class _ScheduleCompareViewState extends State<ScheduleCompareView> {
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    final dt = DateKeyUtils.parseDateKey(DateKeyUtils.todayKey());
    _year = dt.year;
    _month = dt.month;
  }

  void _stepMonth(int delta) {
    final anchor = DateKeyUtils.monthStartKey(_year, _month);
    final shifted = DateKeyUtils.parseDateKey(
      DateKeyUtils.addMonths(anchor, delta),
    );
    setState(() {
      _year = shifted.year;
      _month = shifted.month;
    });
  }

  static const Color _emerald = Color(0xFF34C759);

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final allFriends = store.sharedSchedules;
    final activeFriends = allFriends.where((s) => s.isVisible).toList();

    final daysCount = DateKeyUtils.daysInMonth(_year, _month);
    final todayKey = DateKeyUtils.todayKey();

    // Index friend entries by dateKey for fast lookup
    final friendMaps = <String, Map<String, List<SharedScheduleEntry>>>{};
    for (final f in activeFriends) {
      final map = <String, List<SharedScheduleEntry>>{};
      for (final e in f.entries) {
        map.putIfAbsent(e.dateKey, () => <SharedScheduleEntry>[]).add(e);
      }
      friendMaps[f.id] = map;
    }

    var mutualFreeCount = 0;
    final mutualDays = <String>{};
    for (var d = 1; d <= daysCount; d++) {
      final key = DateKeyUtils.toDateKey(DateTime.utc(_year, _month, d));
      final myBusy = store.shiftsForDate(key, onlyVisibleJobs: true).isNotEmpty;
      final anyFriendBusy = activeFriends.any(
        (f) => (friendMaps[f.id]?[key]?.isNotEmpty ?? false),
      );
      if (!myBusy && !anyFriendBusy && activeFriends.isNotEmpty) {
        mutualFreeCount++;
        mutualDays.add(key);
      }
    }

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: colors.background,
        title: Text(
          l10n.isRu ? 'Сравнение графиков' : 'Compare schedules',
          style: TextStyle(
            fontFamily: smenaFontFamily,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
        ),
      ),
      body: Column(
        children: [
          // Month switcher
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: () => _stepMonth(-1),
                  icon: Icon(
                    Icons.chevron_left_rounded,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  l10n.formatMonthYear(_year, _month),
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: colors.textPrimary,
                  ),
                ),
                IconButton(
                  onPressed: () => _stepMonth(1),
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    color: colors.textPrimary,
                  ),
                ),
              ],
            ),
          ),

          // Friend toggle chips
          if (allFriends.isNotEmpty)
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: allFriends.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final f = allFriends[idx];
                  final col = Color(f.avatarColorValue);
                  return GestureDetector(
                    onTap: () => store.toggleSharedScheduleVisibility(f.id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 140),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: f.isVisible
                            ? col.withValues(alpha: 0.22)
                            : colors.surfaceCard,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: f.isVisible ? col : colors.glassBorder,
                          width: f.isVisible ? 1.2 : 0.6,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: f.isVisible ? col : colors.textMuted,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(
                            f.ownerName,
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: f.isVisible
                                  ? colors.textPrimary
                                  : colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

          // Mutual free days summary banner
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    _emerald.withValues(alpha: 0.22),
                    _emerald.withValues(alpha: 0.08),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _emerald.withValues(alpha: 0.45),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _emerald.withValues(alpha: 0.24),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.celebration_rounded,
                      color: _emerald,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.compareSchedules,
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        Text(
                          activeFriends.isEmpty
                              ? (l10n.isRu
                                  ? 'Включите хотя бы один график выше'
                                  : 'Enable at least one schedule above')
                              : (l10n.isRu
                                  ? 'Подсвечены зеленым в таблице'
                                  : 'Highlighted in emerald below'),
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 11.5,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '$mutualFreeCount',
                    style: const TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: _emerald,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Side-by-side matrix table
          Expanded(
            child: activeFriends.isEmpty
                ? Center(
                    child: Text(
                      l10n.isRu
                          ? 'Выберите друзей для сравнения'
                          : 'Select friends to compare',
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        color: colors.textMuted,
                      ),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      const leftBorderWidth = 3.0;
                      const dayColWidth = 58.0;
                      const minPersonCol = 88.0;
                      final totalCols = 1 + activeFriends.length;
                      final available = constraints.maxWidth -
                          leftBorderWidth -
                          dayColWidth -
                          24;
                      final colWidth = (available / totalCols) < minPersonCol
                          ? minPersonCol
                          : (available / totalCols);

                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: SizedBox(
                          width:
                              leftBorderWidth + dayColWidth + colWidth * totalCols,
                          child: Column(
                            children: [
                              // Header row
                              Container(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  border: Border(
                                    left: const BorderSide(
                                      color: Colors.transparent,
                                      width: leftBorderWidth,
                                    ),
                                    bottom: BorderSide(
                                      color: colors.divider,
                                      width: 0.7,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: dayColWidth,
                                      child: Text(
                                        l10n.isRu ? 'День' : 'Day',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontFamily: smenaFontFamily,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: colors.textMuted,
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: colWidth,
                                      child: _ColumnHeader(
                                        label: l10n.isRu ? 'Вы' : 'You',
                                        color: colors.accentBlue,
                                        colors: colors,
                                      ),
                                    ),
                                    ...activeFriends.map(
                                      (f) => SizedBox(
                                        width: colWidth,
                                        child: _ColumnHeader(
                                          label: f.ownerName,
                                          color: Color(f.avatarColorValue),
                                          colors: colors,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // Days list
                              Expanded(
                                child: ListView.builder(
                                  padding: const EdgeInsets.only(bottom: 32),
                                  itemCount: daysCount,
                                  itemBuilder: (context, index) {
                                    final day = index + 1;
                                    final dt = DateTime.utc(_year, _month, day);
                                    final key = DateKeyUtils.toDateKey(dt);
                                    final isWeekend =
                                        dt.weekday == DateTime.saturday ||
                                            dt.weekday == DateTime.sunday;
                                    final isToday = key == todayKey;
                                    final isMutual = mutualDays.contains(key);
                                    final myShifts = store.shiftsForDate(
                                      key,
                                      onlyVisibleJobs: true,
                                    );

                                    return Container(
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: isMutual
                                            ? _emerald.withValues(alpha: 0.14)
                                            : isWeekend
                                                ? colors.weekendColumn
                                                    .withValues(alpha: 0.55)
                                                : Colors.transparent,
                                        border: Border(
                                          left: BorderSide(
                                            color: isMutual
                                                ? _emerald
                                                : Colors.transparent,
                                            width: 3,
                                          ),
                                          bottom: BorderSide(
                                            color: colors.divider
                                                .withValues(alpha: 0.5),
                                            width: 0.5,
                                          ),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: dayColWidth,
                                            child: Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                Container(
                                                  width: 24,
                                                  height: 24,
                                                  alignment: Alignment.center,
                                                  decoration: isToday
                                                      ? BoxDecoration(
                                                          color:
                                                              colors.todayFill,
                                                          shape:
                                                              BoxShape.circle,
                                                        )
                                                      : null,
                                                  child: Text(
                                                    '$day',
                                                    style: TextStyle(
                                                      fontFamily:
                                                          smenaFontFamily,
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: isToday
                                                          ? colors.todayText
                                                          : isMutual
                                                              ? _emerald
                                                              : colors
                                                                  .textPrimary,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  l10n.weekdayShort(dt.weekday),
                                                  style: TextStyle(
                                                    fontFamily: smenaFontFamily,
                                                    fontSize: 11,
                                                    color: isMutual
                                                        ? _emerald
                                                        : colors.textMuted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),

                                          // My shift cell
                                          SizedBox(
                                            width: colWidth,
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 4,
                                              ),
                                              child: myShifts.isEmpty
                                                  ? _FreeCellBadge(
                                                      isMutual: isMutual,
                                                      colors: colors,
                                                    )
                                                  : _BusyCellPill(
                                                      label: store
                                                              .templateById(
                                                                myShifts.first
                                                                    .templateId,
                                                              )
                                                              ?.shortLabel ??
                                                          '•',
                                                      color: Color(
                                                        store
                                                                .templateById(
                                                                  myShifts.first
                                                                      .templateId,
                                                                )
                                                                ?.colorValue ??
                                                            colors.accentBlue
                                                                .toARGB32(),
                                                      ),
                                                      extraCount:
                                                          myShifts.length - 1,
                                                    ),
                                            ),
                                          ),

                                          // Friend cells
                                          ...activeFriends.map((f) {
                                            final entries =
                                                friendMaps[f.id]?[key] ??
                                                    const [];
                                            return SizedBox(
                                              width: colWidth,
                                              child: Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 4,
                                                ),
                                                child: entries.isEmpty
                                                    ? _FreeCellBadge(
                                                        isMutual: isMutual,
                                                        colors: colors,
                                                      )
                                                    : _BusyCellPill(
                                                        label:
                                                            entries.first.label,
                                                        color: Color(
                                                          entries.first
                                                              .colorValue,
                                                        ),
                                                        extraCount:
                                                            entries.length - 1,
                                                      ),
                                              ),
                                            );
                                          }),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _ColumnHeader extends StatelessWidget {
  const _ColumnHeader({
    required this.label,
    required this.color,
    required this.colors,
  });

  final String label;
  final Color color;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FreeCellBadge extends StatelessWidget {
  const _FreeCellBadge({required this.isMutual, required this.colors});

  final bool isMutual;
  final SmenaColors colors;

  @override
  Widget build(BuildContext context) {
    if (isMutual) {
      return const Center(
        child: Icon(
          Icons.check_circle_rounded,
          size: 16,
          color: Color(0xFF34C759),
        ),
      );
    }
    return Center(
      child: Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          color: colors.textMuted.withValues(alpha: 0.3),
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}

class _BusyCellPill extends StatelessWidget {
  const _BusyCellPill({
    required this.label,
    required this.color,
    this.extraCount = 0,
  });

  final String label;
  final Color color;
  final int extraCount;

  @override
  Widget build(BuildContext context) {
    final text = extraCount > 0 ? '$label +$extraCount' : label;
    return Container(
      height: 26,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.55), width: 0.6),
      ),
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        maxLines: 1,
        style: TextStyle(
          fontFamily: smenaFontFamily,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
