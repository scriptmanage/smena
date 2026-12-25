import '../l10n/smena_l10n.dart';

class HolidayItem {
  const HolidayItem({
    required this.dateKey,
    required this.name,
    required this.countryCode,
  });

  final String dateKey;
  final String name;
  final String countryCode;
}

class HolidaysData {
  static const List<String> supportedCountries = [
    'RU',
    'UA',
    'BY',
    'KZ',
    'US',
    'DE',
  ];

  static final Map<String, List<HolidayItem>> _yearCache = {};

  static String countryLabel(String code, String localeCode) {
    final isRu = localeCode != 'en';
    return switch (code.toUpperCase()) {
      'RU' => isRu ? 'Россия' : 'Russia',
      'UA' => isRu ? 'Украина' : 'Ukraine',
      'BY' => isRu ? 'Беларусь' : 'Belarus',
      'KZ' => isRu ? 'Казахстан' : 'Kazakhstan',
      'US' => isRu ? 'США' : 'USA',
      'DE' => isRu ? 'Германия' : 'Germany',
      _ => code.toUpperCase(),
    };
  }

  static List<HolidayItem> forDate(
    String dateKey,
    List<String> countries,
    String localeCode,
  ) {
    if (countries.isEmpty || !DateKeyUtils.isValidDateKey(dateKey)) {
      return const [];
    }
    final year = int.tryParse(dateKey.substring(0, 4));
    if (year == null) return const [];

    final isRu = localeCode != 'en';
    final result = <HolidayItem>[];
    final seen = <String>{};

    for (final rawCode in countries) {
      final code = rawCode.toUpperCase();
      if (!seen.add(code)) continue;
      final list = _holidaysForYear(year, code, isRu);
      for (final item in list) {
        if (item.dateKey == dateKey) {
          result.add(item);
        }
      }
    }
    return result;
  }

  static Map<String, List<HolidayItem>> forMonth(
    int year,
    int month,
    List<String> countries,
    String localeCode,
  ) {
    if (countries.isEmpty) return const {};
    final prefix =
        '${year.toString().padLeft(4, '0')}-${month.toString().padLeft(2, '0')}-';
    final isRu = localeCode != 'en';
    final map = <String, List<HolidayItem>>{};
    final seen = <String>{};

    for (final rawCode in countries) {
      final code = rawCode.toUpperCase();
      if (!seen.add(code)) continue;
      final list = _holidaysForYear(year, code, isRu);
      for (final item in list) {
        if (item.dateKey.startsWith(prefix)) {
          map.putIfAbsent(item.dateKey, () => <HolidayItem>[]).add(item);
        }
      }
    }
    return map;
  }

  static List<HolidayItem> _holidaysForYear(
    int year,
    String countryCode,
    bool isRu,
  ) {
    final cacheKey = '$year:$countryCode:${isRu ? 'ru' : 'en'}';
    final cached = _yearCache[cacheKey];
    if (cached != null) return cached;

    String t(String ru, String en) => isRu ? ru : en;
    final items = <HolidayItem>[];

    void add(int month, int day, String ruName, String enName) {
      items.add(
        HolidayItem(
          dateKey: DateKeyUtils.toDateKey(DateTime.utc(year, month, day)),
          name: t(ruName, enName),
          countryCode: countryCode,
        ),
      );
    }

    void addDate(DateTime dt, String ruName, String enName) {
      items.add(
        HolidayItem(
          dateKey: DateKeyUtils.toDateKey(dt),
          name: t(ruName, enName),
          countryCode: countryCode,
        ),
      );
    }

    switch (countryCode) {
      case 'RU':
        for (var d = 1; d <= 6; d++) {
          add(1, d, 'Новогодние каникулы', 'New Year Holiday');
        }
        add(1, 7, 'Рождество Христово', 'Orthodox Christmas');
        add(1, 8, 'Новогодние каникулы', 'New Year Holiday');
        add(2, 23, 'День защитника Отечества', 'Defender of the Fatherland Day');
        add(3, 8, 'Международный женский день', "International Women's Day");
        add(5, 1, 'Праздник Весны и Труда', 'Spring and Labour Day');
        add(5, 9, 'День Победы', 'Victory Day');
        add(6, 12, 'День России', 'Russia Day');
        add(11, 4, 'День народного единства', 'Unity Day');
      case 'UA':
        add(1, 1, 'Новый год', "New Year's Day");
        add(3, 8, 'Международный женский день', "International Women's Day");
        final orthoEaster = _orthodoxEaster(year);
        addDate(orthoEaster, 'Пасха', 'Orthodox Easter');
        add(5, 1, 'День труда', 'Labour Day');
        add(
          5,
          8,
          'День памяти и победы',
          'Day of Remembrance and Victory',
        );
        addDate(
          DateTime.utc(orthoEaster.year, orthoEaster.month, orthoEaster.day + 49),
          'Троица',
          'Trinity (Pentecost)',
        );
        add(6, 28, 'День Конституции Украины', 'Constitution Day');
        add(7, 15, 'День Украинской Государственности', 'Ukrainian Statehood Day');
        add(8, 24, 'День Независимости Украины', 'Independence Day');
        add(10, 1, 'День защитников и защитниц', 'Defenders Day');
        add(12, 25, 'Рождество Христово', 'Christmas Day');
      case 'BY':
        add(1, 1, 'Новый год', "New Year's Day");
        add(1, 2, 'Новый год', 'New Year Holiday');
        add(1, 7, 'Рождество (православное)', 'Orthodox Christmas');
        add(3, 8, 'День женщин', "Women's Day");
        final orthoEaster = _orthodoxEaster(year);
        addDate(
          DateTime.utc(orthoEaster.year, orthoEaster.month, orthoEaster.day + 9),
          'Радуница',
          'Radunitsa',
        );
        add(5, 1, 'Праздник труда', 'Labour Day');
        add(5, 9, 'День Победы', 'Victory Day');
        add(7, 3, 'День Независимости', 'Independence Day');
        add(11, 7, 'День Октябрьской революции', 'October Revolution Day');
        add(12, 25, 'Рождество (католическое)', 'Christmas Day');
      case 'KZ':
        add(1, 1, 'Новый год', "New Year's Day");
        add(1, 2, 'Новый год', 'New Year Holiday');
        add(1, 7, 'Рождество Христово', 'Orthodox Christmas');
        add(3, 8, 'Международный женский день', "International Women's Day");
        add(3, 21, 'Наурыз мейрамы', 'Nauryz Holiday');
        add(3, 22, 'Наурыз мейрамы', 'Nauryz Holiday');
        add(3, 23, 'Наурыз мейрамы', 'Nauryz Holiday');
        add(5, 1, 'День единства народа Казахстана', 'Unity Day');
        add(5, 7, 'День защитника Отечества', 'Defender of the Fatherland Day');
        add(5, 9, 'День Победы', 'Victory Day');
        add(7, 6, 'День столицы', 'Capital City Day');
        add(8, 30, 'День Конституции', 'Constitution Day');
        add(10, 25, 'День Республики', 'Republic Day');
        add(12, 16, 'День Независимости', 'Independence Day');
      case 'US':
        add(1, 1, 'Новый год', "New Year's Day");
        addDate(
          _nthWeekdayOfMonth(year, 1, DateTime.monday, 3),
          'День Мартина Лютера Кинга',
          'Martin Luther King Jr. Day',
        );
        addDate(
          _nthWeekdayOfMonth(year, 2, DateTime.monday, 3),
          'День президентов',
          "Presidents' Day",
        );
        addDate(
          _lastWeekdayOfMonth(year, 5, DateTime.monday),
          'День поминовения',
          'Memorial Day',
        );
        add(6, 19, 'День освобождения (Juneteenth)', 'Juneteenth');
        add(7, 4, 'День независимости США', 'Independence Day');
        addDate(
          _nthWeekdayOfMonth(year, 9, DateTime.monday, 1),
          'День труда',
          'Labor Day',
        );
        addDate(
          _nthWeekdayOfMonth(year, 10, DateTime.monday, 2),
          'День Колумба',
          'Columbus Day',
        );
        add(11, 11, 'День ветеранов', 'Veterans Day');
        addDate(
          _nthWeekdayOfMonth(year, 11, DateTime.thursday, 4),
          'День благодарения',
          'Thanksgiving Day',
        );
        add(12, 25, 'Рождество', 'Christmas Day');
      case 'DE':
        add(1, 1, 'Новый год', "New Year's Day");
        final westEaster = _westernEaster(year);
        addDate(
          DateTime.utc(westEaster.year, westEaster.month, westEaster.day - 2),
          'Страстная пятница',
          'Good Friday',
        );
        addDate(
          DateTime.utc(westEaster.year, westEaster.month, westEaster.day + 1),
          'Пасхальный понедельник',
          'Easter Monday',
        );
        add(5, 1, 'День труда', 'Labour Day');
        addDate(
          DateTime.utc(westEaster.year, westEaster.month, westEaster.day + 39),
          'Вознесение Господне',
          'Ascension Day',
        );
        addDate(
          DateTime.utc(westEaster.year, westEaster.month, westEaster.day + 50),
          'Духов понедельник',
          'Whit Monday',
        );
        add(10, 3, 'День германского единства', 'German Unity Day');
        add(12, 25, 'Рождество', 'Christmas Day');
        add(12, 26, 'Второй день Рождества', 'Second Christmas Day');
    }

    final frozen = List<HolidayItem>.unmodifiable(items);
    _yearCache[cacheKey] = frozen;
    return frozen;
  }

  /// Meeus/Jones/Butcher Gregorian Easter algorithm.
  static DateTime _westernEaster(int year) {
    final a = year % 19;
    final b = year ~/ 100;
    final c = year % 100;
    final d = b ~/ 4;
    final e = b % 4;
    final f = (b + 8) ~/ 25;
    final g = (b - f + 1) ~/ 3;
    final h = (19 * a + b - d - g + 15) % 30;
    final i = c ~/ 4;
    final k = c % 4;
    final l = (32 + 2 * e + 2 * i - h - k) % 7;
    final m = (a + 11 * h + 22 * l) ~/ 451;
    final month = (h + l - 7 * m + 114) ~/ 31;
    final day = ((h + l - 7 * m + 114) % 31) + 1;
    return DateTime.utc(year, month, day);
  }

  /// Meeus Julian Easter algorithm converted to the Gregorian calendar.
  static DateTime _orthodoxEaster(int year) {
    final a = year % 4;
    final b = year % 7;
    final c = year % 19;
    final d = (19 * c + 15) % 30;
    final e = (2 * a + 4 * b - d + 34) % 7;
    final month = (d + e + 114) ~/ 31;
    final day = ((d + e + 114) % 31) + 1;
    // Offset between Julian and Gregorian calendars (13 days for 1900..2099).
    final century = year ~/ 100;
    final offset = century - (century ~/ 4) - 2;
    return DateTime.utc(year, month, day + offset);
  }

  static DateTime _nthWeekdayOfMonth(
    int year,
    int month,
    int weekday,
    int nth,
  ) {
    final first = DateTime.utc(year, month, 1);
    final diff = (weekday - first.weekday + 7) % 7;
    return DateTime.utc(year, month, 1 + diff + (nth - 1) * 7);
  }

  static DateTime _lastWeekdayOfMonth(int year, int month, int weekday) {
    final lastDay = DateKeyUtils.daysInMonth(year, month);
    final last = DateTime.utc(year, month, lastDay);
    final diff = (last.weekday - weekday + 7) % 7;
    return DateTime.utc(year, month, lastDay - diff);
  }
}
