import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../l10n/smena_l10n.dart';
import '../../services/backup_service.dart';
import '../../services/ics_service.dart';
import '../../services/pdf_exporter.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

Future<void> showCreateInviteSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const CreateInviteSheet(),
  );
}

enum _InviteRange { month1, month3, month6, year1 }

class CreateInviteSheet extends StatefulWidget {
  const CreateInviteSheet({super.key});

  @override
  State<CreateInviteSheet> createState() => _CreateInviteSheetState();
}

class _CreateInviteSheetState extends State<CreateInviteSheet> {
  final TextEditingController _nameController = TextEditingController();
  int _avatarColorValue = const Color(0xFF2F7CF6).toARGB32();
  _InviteRange _range = _InviteRange.month3;
  bool _busy = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  ({String start, String end}) _computeRange() {
    final today = DateKeyUtils.todayKey();
    final dt = DateKeyUtils.parseDateKey(today);
    final start = DateKeyUtils.monthStartKey(dt.year, dt.month);
    final months = switch (_range) {
      _InviteRange.month1 => 1,
      _InviteRange.month3 => 3,
      _InviteRange.month6 => 6,
      _InviteRange.year1 => 12,
    };
    final endAnchor = DateKeyUtils.addMonths(start, months - 1);
    final endDt = DateKeyUtils.parseDateKey(endAnchor);
    final end = DateKeyUtils.monthEndKey(endDt.year, endDt.month);
    return (start: start, end: end);
  }

  String _resolvedOwnerName(SmenaL10n l10n) {
    final raw = _nameController.text.trim();
    return raw.isEmpty ? (l10n.isRu ? 'Мой график' : 'My Schedule') : raw;
  }

  String _rangeLabel(_InviteRange r, SmenaL10n l10n) => switch (r) {
        _InviteRange.month1 => l10n.isRu ? '1 мес.' : '1 mo',
        _InviteRange.month3 => l10n.isRu ? '3 мес.' : '3 mo',
        _InviteRange.month6 => l10n.isRu ? '6 мес.' : '6 mo',
        _InviteRange.year1 => l10n.isRu ? '1 год' : '1 yr',
      };

  Future<void> _copyCode(String code, SmenaL10n l10n) async {
    await Clipboard.setData(ClipboardData(text: code));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          l10n.isRu ? 'Код приглашения скопирован' : 'Invite code copied',
        ),
      ),
    );
  }

  Future<void> _shareInviteFile(
    SmenaStore store,
    ({String start, String end}) range,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await BackupService.shareInviteFile(
        store,
        ownerName: _resolvedOwnerName(store.l10n),
        avatarColorValue: _avatarColorValue,
        startKey: range.start,
        endKey: range.end,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareIcs(
    SmenaStore store,
    ({String start, String end}) range,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await IcsService.shareIcs(
        store,
        startKey: range.start,
        endKey: range.end,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareMonthPdf(SmenaStore store) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final dt = DateKeyUtils.parseDateKey(DateKeyUtils.todayKey());
      final bytes = await PdfExporter.buildMonthPdf(store, dt.year, dt.month);
      await PdfExporter.sharePdf(
        bytes,
        'smena_${dt.year}_${dt.month.toString().padLeft(2, '0')}.pdf',
        subject: store.l10n.formatMonthYear(dt.year, dt.month),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final range = _computeRange();

    String inviteCode = '';
    String? encodeError;
    try {
      inviteCode = BackupService.createInviteCode(
        store,
        ownerName: _resolvedOwnerName(l10n),
        avatarColorValue: _avatarColorValue,
        startKey: range.start,
        endKey: range.end,
      );
    } catch (e) {
      encodeError = e.toString();
    }
    final canShowQr = encodeError == null &&
        inviteCode.isNotEmpty &&
        inviteCode.length <= 1800;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border.all(color: colors.glassBorder, width: 0.5),
      ),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: colors.textMuted.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.isRu ? 'Создать приглашение' : 'Create invite',
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: colors.textPrimary,
                    ),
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
              padding: EdgeInsets.fromLTRB(20, 6, 20, 24 + bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.isRu ? 'Ваше имя' : 'Your name',
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) => setState(() {}),
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      color: colors.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: l10n.isRu ? 'Например: Алексей' : 'e.g. Alex',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.isRu ? 'Цвет аватара' : 'Avatar color',
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: smenaPaletteColors.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        final swatch = smenaPaletteColors[idx];
                        final val = swatch.toARGB32();
                        final selected = val == _avatarColorValue;
                        return GestureDetector(
                          onTap: () => setState(() => _avatarColorValue = val),
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: swatch,
                              shape: BoxShape.circle,
                              border: selected
                                  ? Border.all(
                                      color: colors.textPrimary,
                                      width: 2.5,
                                    )
                                  : null,
                            ),
                            child: selected
                                ? const Icon(
                                    Icons.check_rounded,
                                    size: 16,
                                    color: Colors.white,
                                  )
                                : null,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    l10n.reportRange,
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: _InviteRange.values.map((r) {
                      final selected = r == _range;
                      return Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: r == _InviteRange.year1 ? 0 : 8,
                          ),
                          child: GestureDetector(
                            onTap: () => setState(() => _range = r),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              decoration: BoxDecoration(
                                color: selected
                                    ? colors.accentBlue
                                    : colors.surfaceElevated,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: selected
                                      ? colors.accentBlue
                                      : colors.glassBorder,
                                  width: 0.6,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                _rangeLabel(r, l10n),
                                style: TextStyle(
                                  fontFamily: smenaFontFamily,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: selected
                                      ? Colors.white
                                      : colors.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),

                  // QR Card
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: canShowQr
                          ? Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                QrImageView(
                                  data: inviteCode,
                                  version: QrVersions.auto,
                                  size: 196,
                                  backgroundColor: Colors.white,
                                  gapless: true,
                                  errorCorrectionLevel: QrErrorCorrectLevel.L,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${_resolvedOwnerName(l10n)} • ${_rangeLabel(_range, l10n)}',
                                  style: const TextStyle(
                                    fontFamily: smenaFontFamily,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFF1C1C1E),
                                  ),
                                ),
                              ],
                            )
                          : SizedBox(
                              width: 210,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.qr_code_2_rounded,
                                    size: 56,
                                    color: Color(0xFF6C6C70),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    encodeError ??
                                        (l10n.isRu
                                            ? 'График слишком большой для QR. Выберите «1 мес.» или отправьте файл .smena-invite.'
                                            : 'Schedule is too large for a QR code. Choose 1 mo or share the .smena-invite file.'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontFamily: smenaFontFamily,
                                      fontSize: 12,
                                      color: Color(0xFF48484A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Primary Share File button
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _shareInviteFile(store, range),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2F7CF6),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(26),
                        ),
                      ),
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.ios_share_rounded, size: 20),
                      label: Text(
                        l10n.isRu
                            ? 'Поделиться (.smena-invite)'
                            : 'Share (.smena-invite)',
                        style: const TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Copy Code button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: inviteCode.isEmpty
                          ? null
                          : () => _copyCode(inviteCode, l10n),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colors.textPrimary,
                        side: BorderSide(color: colors.glassBorder),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: Text(
                        l10n.isRu ? 'Скопировать код' : 'Copy invite code',
                        style: const TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Secondary exports: PDF & .ics
                  Row(
                    children: [
                      Expanded(
                        child: _SecondaryExportButton(
                          icon: Icons.picture_as_pdf_rounded,
                          label: l10n.isRu ? 'Экспорт PDF' : 'Export PDF',
                          color: colors.shiftDayRed,
                          colors: colors,
                          onTap: () => _shareMonthPdf(store),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _SecondaryExportButton(
                          icon: Icons.event_rounded,
                          label: l10n.isRu ? 'Экспорт .ics' : 'Export .ics',
                          color: colors.shiftVacationAmber,
                          colors: colors,
                          onTap: () => _shareIcs(store, range),
                        ),
                      ),
                    ],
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

class _SecondaryExportButton extends StatelessWidget {
  const _SecondaryExportButton({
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
      color: colors.surfaceElevated,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.glassBorder, width: 0.5),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: smenaFontFamily,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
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
