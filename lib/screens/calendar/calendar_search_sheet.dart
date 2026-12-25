import 'package:material_ui/material_ui.dart';

import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

/// Instant search modal over shifts, notes, locations, and events.
/// Returns the selected `dateKey` so the caller can jump straight to that day.
Future<String?> showCalendarSearchSheet(
  BuildContext context, {
  required SmenaStore store,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.65),
    builder: (ctx) => CalendarSearchSheet(store: store),
  );
}

class CalendarSearchSheet extends StatefulWidget {
  const CalendarSearchSheet({super.key, required this.store});

  final SmenaStore store;

  @override
  State<CalendarSearchSheet> createState() => _CalendarSearchSheetState();
}

class _CalendarSearchSheetState extends State<CalendarSearchSheet> {
  final TextEditingController _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = SmenaColors.of(context);
    final l10n = widget.store.l10n;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final results = widget.store.search(_query);

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (ctx, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0E0E10) : colors.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(color: colors.glassBorder, width: 0.6),
            ),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Column(
                  children: [
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.textMuted.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _controller,
                            autofocus: true,
                            onChanged: (v) => setState(() => _query = v),
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 16,
                              color: colors.textPrimary,
                            ),
                            decoration: InputDecoration(
                              hintText: l10n.searchHint,
                              prefixIcon: Icon(
                                Icons.search_rounded,
                                color: colors.textSecondary,
                              ),
                              suffixIcon: _query.isNotEmpty
                                  ? IconButton(
                                      icon: Icon(
                                        Icons.close_rounded,
                                        color: colors.textSecondary,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        _controller.clear();
                                        setState(() => _query = '');
                                      },
                                    )
                                  : null,
                              filled: true,
                              fillColor: colors.surfaceElevated,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(
                            l10n.cancel,
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              color: colors.accentBlue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Divider(height: 0.6, color: colors.divider),
              Expanded(
                child: _query.trim().isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.search_rounded,
                              size: 44,
                              color: colors.textMuted,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              l10n.searchHint,
                              style: TextStyle(
                                fontFamily: smenaFontFamily,
                                fontSize: 15,
                                color: colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    : results.isEmpty
                        ? Center(
                            child: Text(
                              l10n.noResults,
                              style: TextStyle(
                                fontFamily: smenaFontFamily,
                                fontSize: 15,
                                color: colors.textSecondary,
                              ),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                            itemCount: results.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 8),
                            itemBuilder: (_, index) {
                              final item = results[index];
                              return Material(
                                color: colors.surfaceCard,
                                borderRadius: BorderRadius.circular(16),
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(16),
                                  onTap: () => Navigator.of(context).pop(item.dateKey),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 36,
                                          height: 36,
                                          decoration: BoxDecoration(
                                            color: Color(item.colorValue)
                                                .withValues(alpha: 0.2),
                                            borderRadius:
                                                BorderRadius.circular(10),
                                          ),
                                          child: Icon(
                                            item.isShift
                                                ? Icons.work_history_rounded
                                                : Icons.event_rounded,
                                            color: Color(item.colorValue),
                                            size: 20,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.title,
                                                style: TextStyle(
                                                  fontFamily: smenaFontFamily,
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                  color: colors.textPrimary,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              if (item.subtitle.isNotEmpty) ...[
                                                const SizedBox(height: 2),
                                                Text(
                                                  item.subtitle,
                                                  style: TextStyle(
                                                    fontFamily: smenaFontFamily,
                                                    fontSize: 12,
                                                    color: colors.textSecondary,
                                                  ),
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          l10n.formatShortDate(item.dateKey),
                                          style: TextStyle(
                                            fontFamily: smenaFontFamily,
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: colors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        );
      },
    );
  }
}
