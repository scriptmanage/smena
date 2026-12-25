import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../l10n/smena_l10n.dart';
import '../../models/shared_schedule.dart';
import '../../services/ics_service.dart';
import '../../services/pdf_exporter.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';
import 'create_invite_sheet.dart';
import 'import_schedule_sheet.dart';
import 'schedule_compare_view.dart';

class ShareScreen extends StatelessWidget {
  const ShareScreen({super.key});

  Future<void> _exportMonthPdf(BuildContext context, SmenaStore store) async {
    try {
      final dt = DateKeyUtils.parseDateKey(DateKeyUtils.todayKey());
      final bytes = await PdfExporter.buildMonthPdf(store, dt.year, dt.month);
      await PdfExporter.sharePdf(
        bytes,
        'smena_${dt.year}_${dt.month.toString().padLeft(2, '0')}.pdf',
        subject: store.l10n.formatMonthYear(dt.year, dt.month),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF: $e')),
      );
    }
  }

  Future<void> _exportYearPdf(BuildContext context, SmenaStore store) async {
    try {
      final dt = DateKeyUtils.parseDateKey(DateKeyUtils.todayKey());
      final bytes = await PdfExporter.buildYearPdf(store, dt.year);
      await PdfExporter.sharePdf(
        bytes,
        'smena_${dt.year}.pdf',
        subject: '${dt.year}',
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('PDF: $e')),
      );
    }
  }

  Future<void> _exportIcs(BuildContext context, SmenaStore store) async {
    try {
      await IcsService.shareIcs(store);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('ICS: $e')),
      );
    }
  }

  Future<void> _openPlusMenu(BuildContext context, SmenaStore store) async {
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: colors.surfaceCard,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: colors.glassBorder, width: 0.5),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.textMuted.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 14),
              _MenuTile(
                icon: Icons.qr_code_2_rounded,
                color: const Color(0xFF2F7CF6),
                title: l10n.isRu ? 'Создать приглашение' : 'Create invite',
                subtitle: l10n.isRu
                    ? 'QR-код, текстовый код или файл'
                    : 'QR code, text code, or file',
                colors: colors,
                onTap: () {
                  Navigator.of(ctx).pop();
                  showCreateInviteSheet(context);
                },
              ),
              _MenuTile(
                icon: Icons.person_add_alt_1_rounded,
                color: const Color(0xFF34C759),
                title: l10n.isRu ? 'Импортировать график' : 'Import schedule',
                subtitle: l10n.isRu
                    ? 'Из кода SMENA1, JSON или .ics'
                    : 'From SMENA1 code, JSON, or .ics',
                colors: colors,
                onTap: () {
                  Navigator.of(ctx).pop();
                  showImportScheduleSheet(context);
                },
              ),
              _MenuTile(
                icon: Icons.picture_as_pdf_rounded,
                color: colors.shiftDayRed,
                title: l10n.isRu ? 'Экспорт PDF (месяц)' : 'Export PDF (month)',
                subtitle: l10n.isRu
                    ? 'Печатный календарь смен'
                    : 'Printable shift calendar',
                colors: colors,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _exportMonthPdf(context, store);
                },
              ),
              _MenuTile(
                icon: Icons.event_rounded,
                color: colors.shiftVacationAmber,
                title: l10n.exportIcs,
                subtitle: l10n.isRu
                    ? 'Совместим с Google и Apple Calendar'
                    : 'Works with Google & Apple Calendar',
                colors: colors,
                onTap: () {
                  Navigator.of(ctx).pop();
                  _exportIcs(context, store);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  int _computeMutualFreeThisMonth(SmenaStore store) {
    final activeFriends =
        store.sharedSchedules.where((s) => s.isVisible).toList();
    if (activeFriends.isEmpty) return 0;
    final dt = DateKeyUtils.parseDateKey(DateKeyUtils.todayKey());
    final daysCount = DateKeyUtils.daysInMonth(dt.year, dt.month);
    final friendBusySets = activeFriends
        .map((f) => f.entries.map((e) => e.dateKey).toSet())
        .toList();
    var count = 0;
    for (var d = 1; d <= daysCount; d++) {
      final key = DateKeyUtils.toDateKey(DateTime.utc(dt.year, dt.month, d));
      if (store.shiftsForDate(key, onlyVisibleJobs: true).isNotEmpty) continue;
      if (friendBusySets.any((s) => s.contains(key))) continue;
      count++;
    }
    return count;
  }

  Future<void> _confirmDeleteFriend(
    BuildContext context,
    SmenaStore store,
    SharedSchedule schedule,
  ) async {
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surfaceCard,
        title: Text(
          l10n.isRu ? 'Удалить график?' : 'Remove schedule?',
          style: TextStyle(color: colors.textPrimary),
        ),
        content: Text(
          schedule.ownerName,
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
    if (ok == true) {
      store.deleteSharedSchedule(schedule.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final friends = store.sharedSchedules;

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Exact header matching Dropped Image (3).png
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.shareTitle,
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 33,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  Material(
                    color: colors.surfaceCard,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: () => _openPlusMenu(context, store),
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: colors.glassBorder,
                            width: 0.7,
                          ),
                        ),
                        child: Icon(
                          Icons.add_rounded,
                          size: 25,
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: friends.isEmpty
                  ? _buildEmptyHero(context, l10n, colors)
                  : _buildPopulated(context, store, friends, colors),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyHero(
    BuildContext context,
    SmenaL10n l10n,
    SmenaColors colors,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 120),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: MediaQuery.of(context).size.height * 0.65,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const _OverlappingAvatarsHero(),
            const SizedBox(height: 36),
            Text(
              l10n.isRu
                  ? 'Совместный доступ\nк календарю'
                  : 'Share your\nschedule',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: smenaFontFamily,
                fontSize: 27,
                fontWeight: FontWeight.w700,
                height: 1.18,
                letterSpacing: -0.4,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Text(
                l10n.isRu
                    ? 'Делитесь своим рабочим графиком с друзьями, семьей или коллегами и оставайтесь в курсе дел друг друга.'
                    : 'Share your work schedule with friends, family, or colleagues and stay aligned effortlessly.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 15.5,
                  height: 1.38,
                  color: colors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 44),
            SizedBox(
              width: double.infinity,
              height: 54,
              child: ElevatedButton(
                onPressed: () => showCreateInviteSheet(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2F7CF6),
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(27),
                  ),
                ),
                child: Text(
                  l10n.isRu ? 'Создать приглашение' : 'Create invite',
                  style: const TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => showImportScheduleSheet(context),
              child: Text(
                l10n.isRu
                    ? 'У меня есть код / файл приглашения'
                    : 'I have an invite code or file',
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colors.accentBlue,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPopulated(
    BuildContext context,
    SmenaStore store,
    List<SharedSchedule> friends,
    SmenaColors colors,
  ) {
    final l10n = store.l10n;
    final mutualCount = _computeMutualFreeThisMonth(store);
    const emerald = Color(0xFF34C759);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
      children: [
        // Prominent Compare Schedules button card
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ScheduleCompareView()),
            ),
            borderRadius: BorderRadius.circular(22),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    emerald.withValues(alpha: 0.25),
                    emerald.withValues(alpha: 0.08),
                  ],
                ),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: emerald.withValues(alpha: 0.45),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: emerald.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.compare_arrows_rounded,
                      color: emerald,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.isRu ? 'Сравнить графики' : 'Compare schedules',
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          l10n.isRu
                              ? 'Общих выходных в этом месяце: $mutualCount'
                              : 'Mutual free days this month: $mutualCount',
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 13,
                            color: colors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: colors.textPrimary,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Create & Import primary row
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () => showCreateInviteSheet(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2F7CF6),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.qr_code_2_rounded, size: 19),
                  label: Text(
                    l10n.isRu ? 'Пригласить' : 'Invite',
                    style: const TextStyle(
                      fontFamily: smenaFontFamily,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: () => showImportScheduleSheet(context),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: colors.surfaceCard,
                    foregroundColor: colors.textPrimary,
                    side: BorderSide(color: colors.glassBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 19),
                  label: Text(
                    l10n.isRu ? 'Импорт' : 'Import',
                    style: const TextStyle(
                      fontFamily: smenaFontFamily,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),

        Text(
          l10n.sharedWithMe,
          style: TextStyle(
            fontFamily: smenaFontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 10),

        ...friends.map((f) {
          final col = Color(f.avatarColorValue);
          final initial = f.ownerName.trim().isNotEmpty
              ? f.ownerName.trim()[0].toUpperCase()
              : '?';
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            decoration: BoxDecoration(
              color: colors.surfaceCard,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: colors.glassBorder, width: 0.6),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: col,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        f.ownerName,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      Text(
                        l10n.isRu
                            ? '${f.entries.length} записей'
                            : '${f.entries.length} entries',
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 12.5,
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: f.isVisible,
                  onChanged: (_) => store.toggleSharedScheduleVisibility(f.id),
                ),
                IconButton(
                  onPressed: () => _confirmDeleteFriend(context, store, f),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 20,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
          );
        }),

        const SizedBox(height: 16),
        Text(
          l10n.sectionExport,
          style: TextStyle(
            fontFamily: smenaFontFamily,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _QuickExportTile(
                icon: Icons.picture_as_pdf_rounded,
                label: l10n.isRu ? 'PDF Месяц' : 'PDF Month',
                color: colors.shiftDayRed,
                colors: colors,
                onTap: () => _exportMonthPdf(context, store),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickExportTile(
                icon: Icons.calendar_view_month_rounded,
                label: l10n.isRu ? 'PDF Год' : 'PDF Year',
                color: colors.shiftNightBlue,
                colors: colors,
                onTap: () => _exportYearPdf(context, store),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _QuickExportTile(
                icon: Icons.event_rounded,
                label: '.ics',
                color: colors.shiftVacationAmber,
                colors: colors,
                onTap: () => _exportIcs(context, store),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final SmenaColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 22),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontFamily: smenaFontFamily,
          fontSize: 15.5,
          fontWeight: FontWeight.w600,
          color: colors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontFamily: smenaFontFamily,
          fontSize: 12.5,
          color: colors.textSecondary,
        ),
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: colors.textMuted),
    );
  }
}

class _QuickExportTile extends StatelessWidget {
  const _QuickExportTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.colors,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final SmenaColors colors;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: colors.surfaceCard,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: colors.glassBorder, width: 0.6),
          ),
          child: Column(
            children: [
              Icon(icon, color: color, size: 22),
              const SizedBox(height: 6),
              Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Original overlapping vector portrait badges inspired by Dropped Image (3).png
/// (custom flat-shaded geometric illustration — no third-party Memojis).
class _OverlappingAvatarsHero extends StatelessWidget {
  const _OverlappingAvatarsHero();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: 280,
      height: 158,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          // Left: Иван (blue pill)
          Positioned(
            left: 10,
            top: 22,
            child: _AvatarBadge(
              size: 94,
              name: 'Иван',
              pillColor: const Color(0xFF2F7CF6),
              style: _AvatarStyle.ivan,
              isDark: isDark,
            ),
          ),
          // Right: София (pink pill)
          Positioned(
            right: 10,
            top: 22,
            child: _AvatarBadge(
              size: 94,
              name: 'София',
              pillColor: const Color(0xFFEC4899),
              style: _AvatarStyle.sofia,
              isDark: isDark,
            ),
          ),
          // Center (largest, in front): Эмма (orange pill)
          Positioned(
            top: 0,
            child: _AvatarBadge(
              size: 126,
              name: 'Эмма',
              pillColor: const Color(0xFFF5A623),
              style: _AvatarStyle.emma,
              isDark: isDark,
              elevated: true,
            ),
          ),
        ],
      ),
    );
  }
}

enum _AvatarStyle { ivan, emma, sofia }

class _AvatarBadge extends StatelessWidget {
  const _AvatarBadge({
    required this.size,
    required this.name,
    required this.pillColor,
    required this.style,
    required this.isDark,
    this.elevated = false,
  });

  final double size;
  final String name;
  final Color pillColor;
  final _AvatarStyle style;
  final bool isDark;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final ringColor = isDark ? const Color(0xFF1C1C1F) : const Color(0xFFE5E5EA);
    return SizedBox(
      width: size,
      height: size + 16,
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ringColor,
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: elevated ? 0.14 : 0.08)
                    : Colors.black.withValues(alpha: 0.08),
                width: elevated ? 1.5 : 1.0,
              ),
              boxShadow: elevated
                  ? [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.65 : 0.18,
                        ),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            child: ClipOval(
              child: CustomPaint(
                size: Size(size, size),
                painter: _StylizedAvatarPainter(style: style, isDark: isDark),
              ),
            ),
          ),
          Positioned(
            bottom: 0,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: elevated ? 18 : 13,
                vertical: elevated ? 6 : 4.5,
              ),
              decoration: BoxDecoration(
                color: pillColor,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: pillColor.withValues(alpha: 0.45),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Text(
                name,
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: elevated ? 15 : 12.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.05,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StylizedAvatarPainter extends CustomPainter {
  const _StylizedAvatarPainter({required this.style, required this.isDark});

  final _AvatarStyle style;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;

    // Subtle radial backdrop gradient matching each pill accent
    final bgTop = switch (style) {
      _AvatarStyle.ivan => isDark ? const Color(0xFF1A2538) : const Color(0xFFDCE8FF),
      _AvatarStyle.emma => isDark ? const Color(0xFF2B241A) : const Color(0xFFFFF0D4),
      _AvatarStyle.sofia => isDark ? const Color(0xFF2C1B26) : const Color(0xFFFDE0EE),
    };
    final bgBottom = isDark ? const Color(0xFF111113) : const Color(0xFFF2F2F7);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [bgTop, bgBottom],
        ).createShader(Offset.zero & size),
    );

    final skinColor = switch (style) {
      _AvatarStyle.ivan => const Color(0xFFF0C4A0),
      _AvatarStyle.emma => const Color(0xFFF8D6BC),
      _AvatarStyle.sofia => const Color(0xFFE7B896),
    };
    final skinShadow = switch (style) {
      _AvatarStyle.ivan => const Color(0xFFDDA984),
      _AvatarStyle.emma => const Color(0xFFE7BA9A),
      _AvatarStyle.sofia => const Color(0xFFD29E79),
    };
    final hairColor = switch (style) {
      _AvatarStyle.ivan => const Color(0xFF3E2A1E),
      _AvatarStyle.emma => const Color(0xFFE9C46A),
      _AvatarStyle.sofia => const Color(0xFF222228),
    };
    final shirtColor = switch (style) {
      _AvatarStyle.ivan => const Color(0xFF3B7DD8),
      _AvatarStyle.emma => const Color(0xFF38A3B8),
      _AvatarStyle.sofia => const Color(0xFFF4F4F6),
    };

    // Shoulders / torso
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.94),
        width: w * 0.78,
        height: h * 0.44,
      ),
      Paint()..color = shirtColor,
    );

    // Extra collar / coat details
    if (style == _AvatarStyle.sofia) {
      // Teal top under white blazer
      final vPath = Path()
        ..moveTo(cx - w * 0.13, h * 0.72)
        ..lineTo(cx, h * 0.98)
        ..lineTo(cx + w * 0.13, h * 0.72)
        ..close();
      canvas.drawPath(vPath, Paint()..color = const Color(0xFF2D9CDB));
    } else if (style == _AvatarStyle.emma) {
      // Scrub V-neck + minimal stethoscope arc
      final vPath = Path()
        ..moveTo(cx - w * 0.11, h * 0.73)
        ..lineTo(cx, h * 0.87)
        ..lineTo(cx + w * 0.11, h * 0.73)
        ..close();
      canvas.drawPath(vPath, Paint()..color = skinShadow);
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(cx, h * 0.79),
          width: w * 0.34,
          height: h * 0.22,
        ),
        0.15,
        2.84,
        false,
        Paint()
          ..color = const Color(0xFF1F2937)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.028
          ..strokeCap = StrokeCap.round,
      );
    } else {
      // Simple collared shirt V
      final collar = Path()
        ..moveTo(cx - w * 0.11, h * 0.74)
        ..lineTo(cx, h * 0.86)
        ..lineTo(cx + w * 0.11, h * 0.74)
        ..close();
      canvas.drawPath(collar, Paint()..color = const Color(0xFF2A5CA6));
    }

    // Back hair layer for long hairstyles
    if (style == _AvatarStyle.emma) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, h * 0.50),
            width: w * 0.52,
            height: h * 0.50,
          ),
          Radius.circular(w * 0.24),
        ),
        Paint()..color = hairColor,
      );
    } else if (style == _AvatarStyle.sofia) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, h * 0.52),
            width: w * 0.50,
            height: h * 0.52,
          ),
          Radius.circular(w * 0.22),
        ),
        Paint()..color = hairColor,
      );
    }

    // Neck
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(cx, h * 0.69),
          width: w * 0.16,
          height: h * 0.18,
        ),
        Radius.circular(w * 0.06),
      ),
      Paint()..color = skinShadow,
    );

    // Ears
    final earPaint = Paint()..color = skinShadow;
    canvas.drawCircle(Offset(cx - w * 0.20, h * 0.49), w * 0.045, earPaint);
    canvas.drawCircle(Offset(cx + w * 0.20, h * 0.49), w * 0.045, earPaint);

    // Face
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, h * 0.48),
        width: w * 0.40,
        height: h * 0.44,
      ),
      Paint()..color = skinColor,
    );

    // Soft blush cheeks
    final blushColor = switch (style) {
      _AvatarStyle.emma => const Color(0x38FF6B81),
      _AvatarStyle.sofia => const Color(0x30EC4899),
      _AvatarStyle.ivan => const Color(0x1EE57373),
    };
    final blushPaint = Paint()..color = blushColor;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx - w * 0.11, h * 0.54),
        width: w * 0.08,
        height: h * 0.045,
      ),
      blushPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + w * 0.11, h * 0.54),
        width: w * 0.08,
        height: h * 0.045,
      ),
      blushPaint,
    );

    // Front hair bangs
    final hairPaint = Paint()..color = hairColor;
    if (style == _AvatarStyle.ivan) {
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(cx, h * 0.36),
          width: w * 0.44,
          height: h * 0.28,
        ),
        3.0,
        3.42,
        true,
        hairPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx - w * 0.06, h * 0.28),
          width: w * 0.24,
          height: h * 0.14,
        ),
        hairPaint,
      );
    } else if (style == _AvatarStyle.emma) {
      final bangs = Path()
        ..moveTo(cx - w * 0.22, h * 0.42)
        ..quadraticBezierTo(cx - w * 0.18, h * 0.20, cx, h * 0.22)
        ..quadraticBezierTo(cx + w * 0.20, h * 0.20, cx + w * 0.22, h * 0.42)
        ..quadraticBezierTo(cx + w * 0.08, h * 0.30, cx - w * 0.04, h * 0.35)
        ..quadraticBezierTo(cx - w * 0.14, h * 0.32, cx - w * 0.22, h * 0.42)
        ..close();
      canvas.drawPath(bangs, hairPaint);
    } else {
      final bangs = Path()
        ..moveTo(cx - w * 0.21, h * 0.40)
        ..quadraticBezierTo(cx - w * 0.16, h * 0.22, cx, h * 0.23)
        ..quadraticBezierTo(cx + w * 0.18, h * 0.22, cx + w * 0.21, h * 0.40)
        ..quadraticBezierTo(cx + w * 0.05, h * 0.31, cx, h * 0.33)
        ..quadraticBezierTo(cx - w * 0.05, h * 0.31, cx - w * 0.21, h * 0.40)
        ..close();
      canvas.drawPath(bangs, hairPaint);
    }

    // Eyes
    final eyeColor = switch (style) {
      _AvatarStyle.emma => const Color(0xFF2B6CB0),
      _ => const Color(0xFF242428),
    };
    final eyePaint = Paint()..color = eyeColor;
    final eyeY = h * 0.47;
    final eyeDx = w * 0.085;
    final eyeR = w * 0.032;
    canvas.drawCircle(Offset(cx - eyeDx, eyeY), eyeR, eyePaint);
    canvas.drawCircle(Offset(cx + eyeDx, eyeY), eyeR, eyePaint);
    // Tiny catchlight dots
    final lightPaint = Paint()..color = Colors.white;
    canvas.drawCircle(
      Offset(cx - eyeDx - eyeR * 0.28, eyeY - eyeR * 0.28),
      eyeR * 0.34,
      lightPaint,
    );
    canvas.drawCircle(
      Offset(cx + eyeDx - eyeR * 0.28, eyeY - eyeR * 0.28),
      eyeR * 0.34,
      lightPaint,
    );

    // Glasses for Sofia
    if (style == _AvatarStyle.sofia) {
      final glassPaint = Paint()
        ..color = const Color(0xFF1F2024)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.022;
      final r = w * 0.072;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx - eyeDx, eyeY), width: r * 2, height: r * 1.55),
          Radius.circular(r * 0.45),
        ),
        glassPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx + eyeDx, eyeY), width: r * 2, height: r * 1.55),
          Radius.circular(r * 0.45),
        ),
        glassPaint,
      );
      canvas.drawLine(
        Offset(cx - eyeDx + r, eyeY),
        Offset(cx + eyeDx - r, eyeY),
        glassPaint,
      );
    }

    // Friendly smile
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(cx, h * 0.56),
        width: w * 0.14,
        height: h * 0.08,
      ),
      0.2,
      2.74,
      false,
      Paint()
        ..color = const Color(0xFF7A3E36)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.024
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _StylizedAvatarPainter oldDelegate) =>
      oldDelegate.style != style || oldDelegate.isDark != isDark;
}
