import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

Future<void> showAboutSmenaSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const AboutSmenaSheet(),
  );
}

class AboutSmenaSheet extends StatelessWidget {
  const AboutSmenaSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    final features = l10n.isRu
        ? const [
            (
              Icons.calendar_month_rounded,
              Color(0xFF3E7BFA),
              'Календарь и быстрая кисть',
              'Месяц, неделя, год, список и рисование сменами с Undo/Redo.',
            ),
            (
              Icons.bar_chart_rounded,
              Color(0xFF34C759),
              'Отчёты и заработок',
              'Почасовая и фикс. оплата, переработки, премии, PDF и CSV экспорт.',
            ),
            (
              Icons.autorenew_rounded,
              Color(0xFFFF5C72),
              'Умные чередования',
              '2/2, Сутки/трое, 4/4, DuPont, Pitman, Panama и свои циклы.',
            ),
            (
              Icons.qr_code_2_rounded,
              Color(0xFF6C8CFF),
              'Обмен графиками',
              'Локальные QR-коды, .smena файлы и поиск общих выходных.',
            ),
            (
              Icons.notifications_active_rounded,
              Color(0xFFF4AF37),
              'Будильники и праздники',
              'Локальные уведомления перед сменой, .ics и резервные копии.',
            ),
          ]
        : const [
            (
              Icons.calendar_month_rounded,
              Color(0xFF3E7BFA),
              'Calendar & Paint Mode',
              'Month, week, year, agenda views and stroke painting with Undo/Redo.',
            ),
            (
              Icons.bar_chart_rounded,
              Color(0xFF34C759),
              'Reports & Earnings',
              'Hourly and fixed pay, overtime, bonuses, PDF and CSV exports.',
            ),
            (
              Icons.autorenew_rounded,
              Color(0xFFFF5C72),
              'Smart Rotations',
              '2/2, 24/72, 4/4, DuPont, Pitman, Panama and custom cycles.',
            ),
            (
              Icons.qr_code_2_rounded,
              Color(0xFF6C8CFF),
              'Schedule Sharing',
              'Offline QR codes, .smena files and shared days-off comparison.',
            ),
            (
              Icons.notifications_active_rounded,
              Color(0xFFF4AF37),
              'Alarms & Holidays',
              'Local shift reminders, public holidays, .ics sync and backups.',
            ),
          ];

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.86,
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
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20, 18, 20, bottomPad + 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Logo & Version header
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF2997FF), Color(0xFF3E7BFA)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF3E7BFA).withValues(alpha: 0.35),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.calendar_view_week_rounded,
                        size: 38,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Smena',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colors.accentBlue.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'v1.0.0 • Open Source • MIT',
                        style: TextStyle(
                          fontFamily: smenaFontFamily,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: colors.accentBlue,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.isRu
                        ? 'Полностью бесплатный и приватный планировщик смен. Все данные хранятся локально на вашем устройстве — без рекламы, трекеров и подписок.'
                        : 'Completely free, private, local-first shift planner. All your data stays on your device — zero ads, zero trackers, zero subscriptions.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: smenaFontFamily,
                      fontSize: 14,
                      height: 1.45,
                      color: colors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Feature list
                  Container(
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: colors.glassBorder, width: 0.5),
                    ),
                    child: Column(
                      children: List.generate(features.length, (i) {
                        final f = features[i];
                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: f.$2.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(f.$1, size: 19, color: f.$2),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          f.$3,
                                          style: TextStyle(
                                            fontFamily: smenaFontFamily,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w600,
                                            color: colors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          f.$4,
                                          style: TextStyle(
                                            fontFamily: smenaFontFamily,
                                            fontSize: 12.5,
                                            height: 1.35,
                                            color: colors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (i < features.length - 1)
                              Divider(color: colors.divider, indent: 60),
                          ],
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // MIT license block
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
                          'MIT License',
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: colors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Copyright (c) 2026 Smena Contributors\n\n'
                          'Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files to deal in the Software without restriction.',
                          style: TextStyle(
                            fontFamily: smenaFontFamily,
                            fontSize: 11.5,
                            height: 1.4,
                            color: colors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.accentBlue,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(l10n.close),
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
