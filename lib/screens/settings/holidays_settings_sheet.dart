import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/holidays.dart';
import '../../state/smena_store.dart';
import '../../theme/smena_theme.dart';

Future<void> showHolidaysSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const HolidaysSettingsSheet(),
  );
}

class HolidaysSettingsSheet extends StatelessWidget {
  const HolidaysSettingsSheet({super.key});

  static const Map<String, String> _flags = {
    'RU': '🇷🇺',
    'BY': '🇧🇾',
    'KZ': '🇰🇿',
    'UA': '🇺🇦',
    'US': '🇺🇸',
    'GB': '🇬🇧',
    'DE': '🇩🇪',
    'FR': '🇫🇷',
    'ES': '🇪🇸',
    'IT': '🇮🇹',
    'PL': '🇵🇱',
    'TR': '🇹🇷',
    'GE': '🇬🇪',
    'AM': '🇦🇲',
    'UZ': '🇺🇿',
  };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SmenaStore>();
    final settings = store.settings;
    final l10n = store.l10n;
    final colors = SmenaColors.of(context);
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final countries = HolidaysData.supportedCountries;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.80,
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
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.holidays,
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: colors.surfaceElevated.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: colors.glassBorder, width: 0.5),
              ),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: colors.shiftVacationAmber.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.celebration_rounded,
                      size: 17,
                      color: colors.shiftVacationAmber,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.isRu
                          ? 'Показывать праздники'
                          : 'Show holiday markers',
                      style: TextStyle(
                        fontFamily: smenaFontFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: colors.textPrimary,
                      ),
                    ),
                  ),
                  Switch.adaptive(
                    value: settings.showHolidayMarkers,
                    activeTrackColor: colors.accentBlue,
                    onChanged: (v) => store.updateSettings(
                      settings.copyWith(showHolidayMarkers: v),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                l10n.isRu ? 'Страны и регионы' : 'Countries & regions',
                style: TextStyle(
                  fontFamily: smenaFontFamily,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: colors.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.fromLTRB(20, 0, 20, bottomPad + 24),
              itemCount: countries.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final code = countries[index];
                final label = HolidaysData.countryLabel(
                  code,
                  settings.localeCode,
                );
                final isSelected = settings.holidayCountries.contains(code);
                final flag = _flags[code] ?? '🏳️';

                return Material(
                  color: isSelected
                      ? colors.accentBlue.withValues(alpha: 0.14)
                      : colors.surfaceElevated.withValues(alpha: 0.50),
                  borderRadius: BorderRadius.circular(14),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      final next = List<String>.from(settings.holidayCountries);
                      if (isSelected) {
                        next.remove(code);
                      } else {
                        next.add(code);
                      }
                      store.updateSettings(
                        settings.copyWith(
                          holidayCountries: next,
                          showHolidayMarkers:
                              next.isNotEmpty ? true : settings.showHolidayMarkers,
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Text(flag, style: const TextStyle(fontSize: 20)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              label,
                              style: TextStyle(
                                fontFamily: smenaFontFamily,
                                fontSize: 15,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: colors.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            code,
                            style: TextStyle(
                              fontFamily: smenaFontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.textMuted,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Icon(
                            isSelected
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            size: 22,
                            color: isSelected
                                ? colors.accentBlue
                                : colors.textMuted,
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
  }
}
