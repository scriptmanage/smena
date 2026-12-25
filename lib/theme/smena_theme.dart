import 'package:material_ui/material_ui.dart';

const String smenaFontFamily = 'SmenaSans';

const List<Color> smenaPaletteColors = [
  Color(0xFFFF5C72), // Day Red
  Color(0xFF6C8CFF), // Night Blue
  Color(0xFFF4AF37), // Vacation Amber
  Color(0xFF3E7BFA), // Accent Blue
  Color(0xFF34C759), // Emerald Green
  Color(0xFF30D5C8), // Teal
  Color(0xFFAF52DE), // Violet
  Color(0xFFFF9F0A), // Orange
  Color(0xFFFF375F), // Crimson
  Color(0xFF5AC8FA), // Sky Blue
  Color(0xFFA2845E), // Warm Bronze
  Color(0xFFFFD60A), // Sun Yellow
  Color(0xFFBF5AF2), // Orchid
  Color(0xFF64D2FF), // Ice Cyan
  Color(0xFF32ADE6), // Cerulean
  Color(0xFF8E8E93), // Slate Gray
];

abstract final class SmenaIcons {
  static const Map<String, IconData> all = {
    'sun': Icons.wb_sunny_rounded,
    'moon': Icons.nights_stay_rounded,
    'palm': Icons.beach_access_rounded,
    'briefcase': Icons.work_rounded,
    'clock': Icons.schedule_rounded,
    'heart': Icons.favorite_rounded,
    'star': Icons.star_rounded,
    'coffee': Icons.coffee_rounded,
    'bolt': Icons.bolt_rounded,
    'home': Icons.home_rounded,
    'car': Icons.directions_car_rounded,
    'med': Icons.medical_services_rounded,
    'shield': Icons.shield_rounded,
    'wrench': Icons.build_rounded,
    'plane': Icons.flight_rounded,
    'school': Icons.school_rounded,
    'phone': Icons.phone_in_talk_rounded,
    'fire': Icons.local_fire_department_rounded,
    'flag': Icons.flag_rounded,
    'check': Icons.check_circle_rounded,
  };

  static List<String> get keys => all.keys.toList(growable: false);

  static IconData iconFor(String key) => all[key] ?? Icons.work_rounded;
}

@immutable
class SmenaColors extends ThemeExtension<SmenaColors> {
  const SmenaColors({
    required this.background,
    required this.surfaceCard,
    required this.weekendColumn,
    required this.surfaceElevated,
    required this.todayFill,
    required this.todayText,
    required this.accentBlue,
    required this.shiftDayRed,
    required this.shiftNightBlue,
    required this.shiftVacationAmber,
    required this.glassBorder,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.divider,
    required this.navBarBg,
  });

  final Color background;
  final Color surfaceCard;
  final Color weekendColumn;
  final Color surfaceElevated;
  final Color todayFill;
  final Color todayText;
  final Color accentBlue;
  final Color shiftDayRed;
  final Color shiftNightBlue;
  final Color shiftVacationAmber;
  final Color glassBorder;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color divider;
  final Color navBarBg;

  static const SmenaColors dark = SmenaColors(
    background: SmenaTheme.oledBg,
    surfaceCard: SmenaTheme.surfaceCard,
    weekendColumn: SmenaTheme.weekendColumn,
    surfaceElevated: SmenaTheme.surfaceElevated,
    todayFill: SmenaTheme.todayFill,
    todayText: SmenaTheme.todayText,
    accentBlue: SmenaTheme.accentBlue,
    shiftDayRed: SmenaTheme.shiftDayRed,
    shiftNightBlue: SmenaTheme.shiftNightBlue,
    shiftVacationAmber: SmenaTheme.shiftVacationAmber,
    glassBorder: SmenaTheme.glassBorder,
    textPrimary: SmenaTheme.textPrimary,
    textSecondary: SmenaTheme.textSecondary,
    textMuted: SmenaTheme.textMuted,
    divider: Color(0xFF2C2C2E),
    navBarBg: Color(0xCC1C1C1F),
  );

  static const SmenaColors light = SmenaColors(
    background: SmenaTheme.lightBg,
    surfaceCard: SmenaTheme.lightSurfaceCard,
    weekendColumn: SmenaTheme.lightWeekendColumn,
    surfaceElevated: SmenaTheme.lightSurfaceElevated,
    todayFill: SmenaTheme.lightTodayFill,
    todayText: SmenaTheme.lightTodayText,
    accentBlue: SmenaTheme.accentBlue,
    shiftDayRed: SmenaTheme.shiftDayRed,
    shiftNightBlue: SmenaTheme.shiftNightBlue,
    shiftVacationAmber: SmenaTheme.shiftVacationAmber,
    glassBorder: SmenaTheme.lightGlassBorder,
    textPrimary: SmenaTheme.lightTextPrimary,
    textSecondary: SmenaTheme.lightTextSecondary,
    textMuted: SmenaTheme.lightTextMuted,
    divider: Color(0xFFE5E5EA),
    navBarBg: Color(0xD9FFFFFF),
  );

  static SmenaColors of(BuildContext context) {
    return Theme.of(context).extension<SmenaColors>() ??
        (Theme.of(context).brightness == Brightness.dark ? dark : light);
  }

  @override
  SmenaColors copyWith({
    Color? background,
    Color? surfaceCard,
    Color? weekendColumn,
    Color? surfaceElevated,
    Color? todayFill,
    Color? todayText,
    Color? accentBlue,
    Color? shiftDayRed,
    Color? shiftNightBlue,
    Color? shiftVacationAmber,
    Color? glassBorder,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? divider,
    Color? navBarBg,
  }) {
    return SmenaColors(
      background: background ?? this.background,
      surfaceCard: surfaceCard ?? this.surfaceCard,
      weekendColumn: weekendColumn ?? this.weekendColumn,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      todayFill: todayFill ?? this.todayFill,
      todayText: todayText ?? this.todayText,
      accentBlue: accentBlue ?? this.accentBlue,
      shiftDayRed: shiftDayRed ?? this.shiftDayRed,
      shiftNightBlue: shiftNightBlue ?? this.shiftNightBlue,
      shiftVacationAmber: shiftVacationAmber ?? this.shiftVacationAmber,
      glassBorder: glassBorder ?? this.glassBorder,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      divider: divider ?? this.divider,
      navBarBg: navBarBg ?? this.navBarBg,
    );
  }

  @override
  SmenaColors lerp(ThemeExtension<SmenaColors>? other, double t) {
    if (other is! SmenaColors) return this;
    return SmenaColors(
      background: Color.lerp(background, other.background, t)!,
      surfaceCard: Color.lerp(surfaceCard, other.surfaceCard, t)!,
      weekendColumn: Color.lerp(weekendColumn, other.weekendColumn, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      todayFill: Color.lerp(todayFill, other.todayFill, t)!,
      todayText: Color.lerp(todayText, other.todayText, t)!,
      accentBlue: Color.lerp(accentBlue, other.accentBlue, t)!,
      shiftDayRed: Color.lerp(shiftDayRed, other.shiftDayRed, t)!,
      shiftNightBlue: Color.lerp(shiftNightBlue, other.shiftNightBlue, t)!,
      shiftVacationAmber:
          Color.lerp(shiftVacationAmber, other.shiftVacationAmber, t)!,
      glassBorder: Color.lerp(glassBorder, other.glassBorder, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      navBarBg: Color.lerp(navBarBg, other.navBarBg, t)!,
    );
  }
}

abstract final class SmenaTheme {
  // Exact OLED dark palette from inspo screenshots
  static const Color oledBg = Color(0xFF000000);
  static const Color surfaceCard = Color(0xFF161618);
  static const Color weekendColumn = Color(0xFF1C1C1F);
  static const Color surfaceElevated = Color(0xFF232326);
  static const Color todayFill = Color(0xFFF2F2F7);
  static const Color todayText = Color(0xFF000000);
  static const Color accentBlue = Color(0xFF3E7BFA);
  static const Color shiftDayRed = Color(0xFFFF5C72);
  static const Color shiftNightBlue = Color(0xFF6C8CFF);
  static const Color shiftVacationAmber = Color(0xFFF4AF37);
  static const Color glassBorder = Color(0x29FFFFFF);
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xFF98989F);
  static const Color textMuted = Color(0xFF636366);

  // Light theme palette
  static const Color lightBg = Color(0xFFF2F2F7);
  static const Color lightSurfaceCard = Color(0xFFFFFFFF);
  static const Color lightWeekendColumn = Color(0xFFEBEBF0);
  static const Color lightSurfaceElevated = Color(0xFFE5E5EA);
  static const Color lightTodayFill = Color(0xFF1C1C1E);
  static const Color lightTodayText = Color(0xFFFFFFFF);
  static const Color lightGlassBorder = Color(0x1F000000);
  static const Color lightTextPrimary = Color(0xFF000000);
  static const Color lightTextSecondary = Color(0xFF6C6C70);
  static const Color lightTextMuted = Color(0xFF8E8E93);

  static ThemeData buildDarkTheme() => _buildTheme(Brightness.dark, SmenaColors.dark);

  static ThemeData buildLightTheme() =>
      _buildTheme(Brightness.light, SmenaColors.light);

  static ThemeData _buildTheme(Brightness brightness, SmenaColors colors) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: colors.accentBlue,
      onPrimary: Colors.white,
      secondary: colors.shiftNightBlue,
      onSecondary: Colors.white,
      error: colors.shiftDayRed,
      onError: Colors.white,
      surface: colors.surfaceCard,
      onSurface: colors.textPrimary,
      surfaceContainerHighest: colors.surfaceElevated,
      onSurfaceVariant: colors.textSecondary,
      outline: colors.divider,
      outlineVariant: colors.glassBorder,
    );

    final baseText = (isDark ? ThemeData.dark() : ThemeData.light()).textTheme.apply(
      fontFamily: smenaFontFamily,
      bodyColor: colors.textPrimary,
      displayColor: colors.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: smenaFontFamily,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.background,
      canvasColor: colors.background,
      cardColor: colors.surfaceCard,
      dividerColor: colors.divider,
      textTheme: baseText.copyWith(
        headlineLarge: baseText.headlineLarge?.copyWith(
          fontSize: 32,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.5,
          color: colors.textPrimary,
        ),
        headlineMedium: baseText.headlineMedium?.copyWith(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: colors.textPrimary,
        ),
        titleLarge: baseText.titleLarge?.copyWith(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: colors.textPrimary,
        ),
        titleMedium: baseText.titleMedium?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: colors.textPrimary,
        ),
        bodyLarge: baseText.bodyLarge?.copyWith(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: colors.textPrimary,
        ),
        bodyMedium: baseText.bodyMedium?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: colors.textSecondary,
        ),
        bodySmall: baseText.bodySmall?.copyWith(
          fontSize: 12,
          fontWeight: FontWeight.w400,
          color: colors.textMuted,
        ),
        labelLarge: baseText.labelLarge?.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: colors.textPrimary,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontFamily: smenaFontFamily,
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: colors.textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: colors.surfaceCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.glassBorder, width: 0.5),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surfaceCard,
        modalBackgroundColor: colors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceElevated,
        hintStyle: TextStyle(color: colors.textMuted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.accentBlue, width: 1.5),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return colors.accentBlue;
          return colors.surfaceElevated;
        }),
      ),
      dividerTheme: DividerThemeData(
        color: colors.divider,
        thickness: 0.5,
        space: 0.5,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.surfaceElevated,
        contentTextStyle: TextStyle(
          fontFamily: smenaFontFamily,
          color: colors.textPrimary,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      extensions: [colors],
    );
  }
}
