import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

/// Pure calendar-day utilities keyed by `"YYYY-MM-DD"`.
/// Uses UTC midnight internally so DST transitions never cause off-by-one bugs.
abstract final class DateKeyUtils {
  static final RegExp _dateKeyRegex = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static bool isValidDateKey(String key) {
    if (!_dateKeyRegex.hasMatch(key)) return false;
    final parts = key.split('-');
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return false;
    if (m < 1 || m > 12 || d < 1 || d > daysInMonth(y, m)) return false;
    return true;
  }

  static String toDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) {
      final now = DateTime.now();
      return DateTime.utc(now.year, now.month, now.day);
    }
    final y = int.tryParse(parts[0]) ?? DateTime.now().year;
    final m = (int.tryParse(parts[1]) ?? 1).clamp(1, 12);
    final maxDay = daysInMonth(y, m);
    final d = (int.tryParse(parts[2]) ?? 1).clamp(1, maxDay);
    return DateTime.utc(y, m, d);
  }

  static String todayKey() => toDateKey(DateTime.now());

  static String addDays(String dateKey, int days) {
    final dt = parseDateKey(dateKey);
    final shifted = DateTime.utc(dt.year, dt.month, dt.day + days);
    return toDateKey(shifted);
  }

  static String addMonths(String dateKey, int months) {
    final dt = parseDateKey(dateKey);
    final totalMonths = (dt.year * 12 + (dt.month - 1)) + months;
    final targetYear = totalMonths ~/ 12;
    final targetMonth = (totalMonths % 12) + 1;
    final targetDay = dt.day.clamp(1, daysInMonth(targetYear, targetMonth));
    return toDateKey(DateTime.utc(targetYear, targetMonth, targetDay));
  }

  static int daysBetween(String startKey, String endKey) {
    final a = parseDateKey(startKey);
    final b = parseDateKey(endKey);
    return b.difference(a).inDays;
  }

  static int weekdayOf(String dateKey) => parseDateKey(dateKey).weekday;

  static int daysInMonth(int year, int month) {
    return DateTime.utc(year, month + 1, 0).day;
  }

  static String monthStartKey(int year, int month) =>
      toDateKey(DateTime.utc(year, month, 1));

  static String monthEndKey(int year, int month) =>
      toDateKey(DateTime.utc(year, month, daysInMonth(year, month)));

  static String yearStartKey(int year) => toDateKey(DateTime.utc(year, 1, 1));

  static String yearEndKey(int year) => toDateKey(DateTime.utc(year, 12, 31));

  static String weekStartKey(String dateKey, int firstDayOfWeek) {
    final wd = weekdayOf(dateKey);
    final delta = (wd - firstDayOfWeek + 7) % 7;
    return addDays(dateKey, -delta);
  }

  static String weekEndKey(String dateKey, int firstDayOfWeek) {
    return addDays(weekStartKey(dateKey, firstDayOfWeek), 6);
  }

  static int isoWeekNumber(String dateKey) {
    final dt = parseDateKey(dateKey);
    final thursday = dt.add(Duration(days: DateTime.thursday - dt.weekday));
    final firstJan = DateTime.utc(thursday.year, 1, 1);
    return ((thursday.difference(firstJan).inDays) ~/ 7) + 1;
  }

  static int compareKeys(String a, String b) => a.compareTo(b);
}

// Top-level convenience wrappers matching the brief directly.
String toDateKey(DateTime dt) => DateKeyUtils.toDateKey(dt);
DateTime parseDateKey(String key) => DateKeyUtils.parseDateKey(key);
String todayKey() => DateKeyUtils.todayKey();
String addDays(String dateKey, int days) => DateKeyUtils.addDays(dateKey, days);
int daysBetween(String startKey, String endKey) =>
    DateKeyUtils.daysBetween(startKey, endKey);

const Map<String, String> kCurrencySymbols = {
  'RUB': '₽',
  'USD': r'$',
  'EUR': '€',
  'UAH': '₴',
  'BYN': 'Br',
  'KZT': '₸',
  'GBP': '£',
};

String currencySymbol(String code) => kCurrencySymbols[code.toUpperCase()] ?? code;

Future<void> initSmenaDateFormatting() async {
  await Future.wait([
    initializeDateFormatting('ru'),
    initializeDateFormatting('en'),
  ]);
}

class SmenaL10n {
  const SmenaL10n(this.localeCode);

  final String localeCode;

  bool get isRu => localeCode != 'en';

  static SmenaL10n of(String localeCode) => SmenaL10n(localeCode);

  String _t(String ru, String en) => isRu ? ru : en;

  // App
  String get appName => _t('Смена', 'Smena');

  // Navigation Tabs
  String get tabCalendar => _t('Календарь', 'Calendar');
  String get tabReports => _t('Отчеты', 'Reports');
  String get tabShare => _t('Поделиться', 'Share');
  String get tabShifts => _t('Смены', 'Shifts');
  String get tabMore => _t('Еще', 'More');

  // Calendar
  String get today => _t('Сегодня', 'Today');
  String get viewMonth => _t('Месяц', 'Month');
  String get viewWeek => _t('Неделя', 'Week');
  String get viewYear => _t('Год', 'Year');
  String get viewAgenda => _t('Список', 'Agenda');
  String get search => _t('Поиск', 'Search');
  String get searchHint => _t('Смены, заметки, события...', 'Shifts, notes, events...');
  String get noResults => _t('Ничего не найдено', 'No results found');
  String get noShiftsThisDay => _t('Нет смен', 'No shifts');
  String get noEventsThisDay => _t('Нет событий', 'No events');
  String get allDay => _t('Весь день', 'All day');
  String get addEvent => _t('Добавить событие', 'Add event');
  String get editEvent => _t('Редактировать событие', 'Edit event');
  String get addShift => _t('Добавить смену', 'Add shift');
  String get editShift => _t('Редактировать смену', 'Edit shift');
  String get weekShort => _t('Н', 'W');
  String get shiftsShort => _t('см.', 'sh.');
  String get hoursShort => _t('ч', 'h');
  String get minutesShort => _t('мин', 'min');
  String get overtime => _t('Переработка', 'Overtime');
  String get bonus => _t('Премия', 'Bonus');
  String get extraPay => _t('Доплата', 'Extra pay');
  String get unpaidBreak => _t('Неоплач. перерыв', 'Unpaid break');
  String get notes => _t('Заметки', 'Notes');
  String get location => _t('Место', 'Location');
  String get holidays => _t('Праздники', 'Holidays');
  String get events => _t('События', 'Events');

  // Paint Mode
  String get paintMode => _t('Режим рисования', 'Paint mode');
  String get eraser => _t('Ластик', 'Eraser');
  String get replaceMode => _t('Замена', 'Replace');
  String get addMode => _t('Добавить', 'Add');
  String get undo => _t('Отменить', 'Undo');
  String get redo => _t('Повторить', 'Redo');
  String get done => _t('Готово', 'Done');

  // Templates & Jobs
  String get templatesTitle => _t('Шаблоны', 'Templates');
  String get segmentShifts => _t('Смены', 'Shifts');
  String get segmentJobs => _t('Работы', 'Jobs');
  String get segmentRotations => _t('Чередование', 'Rotations');
  String get defaultJobName => _t('Моя работа', 'My Job');
  String get addJob => _t('Добавить работу', 'Add job');
  String get editJob => _t('Редактировать работу', 'Edit job');
  String get jobName => _t('Название работы', 'Job name');
  String get hourlyRate => _t('Ставка в час', 'Hourly rate');
  String get fixedPay => _t('Фикс. оплата', 'Fixed pay');
  String get payType => _t('Тип оплаты', 'Pay type');
  String get payHourly => _t('Почасовая', 'Hourly');
  String get payFixed => _t('Фиксированная', 'Fixed');
  String get overtimeMultiplier => _t('Коэф. переработки', 'Overtime multiplier');
  String get bonusPerShift => _t('Премия за смену', 'Bonus per shift');
  String get startTime => _t('Начало', 'Start');
  String get endTime => _t('Конец', 'End');
  String get shiftName => _t('Название смены', 'Shift name');
  String get shortLabel => _t('Короткая метка', 'Short label');
  String get color => _t('Цвет', 'Color');
  String get icon => _t('Иконка', 'Icon');
  String get alarm => _t('Будильник', 'Alarm');
  String get visible => _t('Показывать', 'Visible');
  String get archived => _t('Архив', 'Archived');
  String get reorder => _t('Порядок', 'Reorder');
  String get overnight => _t('Ночная (+1 день)', 'Overnight (+1 day)');

  // Rotations
  String get addRotation => _t('Новое чередование', 'New rotation');
  String get editRotation => _t('Редактировать чередование', 'Edit rotation');
  String get applyRotation => _t('Применить чередование', 'Apply rotation');
  String get rotationName => _t('Название', 'Name');
  String get restDay => _t('Выходной', 'Rest');
  String get startDate => _t('Дата начала', 'Start date');
  String get endDate => _t('Дата окончания', 'End date');
  String get replaceExisting => _t('Заменять существующие', 'Replace existing');
  String get cycleDays => _t('дн. цикл', 'day cycle');
  String get presets => _t('Готовые шаблоны', 'Presets');
  String get customRotations => _t('Мои чередования', 'Custom rotations');

  // Reports
  String get reportsTitle => _t('Отчеты', 'Reports');
  String get reportMonth => _t('Месяц', 'Month');
  String get reportYear => _t('Год', 'Year');
  String get reportRange => _t('Период', 'Range');
  String get totalHours => _t('Всего часов', 'Total hours');
  String get totalEarnings => _t('Заработок', 'Earnings');
  String get totalShifts => _t('Смены', 'Shifts');
  String get baseEarnings => _t('База', 'Base');
  String get overtimeEarnings => _t('Переработка', 'Overtime');
  String get bonusEarnings => _t('Премии', 'Bonuses');
  String get breakdown => _t('Разбивка', 'Breakdown');
  String get customReports => _t('Свои отчеты', 'Custom reports');
  String get addCustomReport => _t('Создать отчет', 'Create report');
  String get exportPdf => _t('Экспорт в PDF', 'Export PDF');
  String get exportCsv => _t('Экспорт в CSV', 'Export CSV');
  String get exportIcs => _t('Экспорт календаря (.ics)', 'Export Calendar (.ics)');

  // Share
  String get shareTitle => _t('Поделиться', 'Share');
  String get shareMySchedule => _t('Поделиться графиком', 'Share my schedule');
  String get shareQr => _t('QR-код', 'QR code');
  String get shareFile => _t('Файл (.smena)', 'File (.smena)');
  String get importSchedule => _t('Импорт графика', 'Import schedule');
  String get sharedWithMe => _t('Графики коллег', 'Shared schedules');
  String get noSharedSchedules => _t(
    'Здесь появятся графики коллег и друзей',
    'Shared schedules from colleagues will appear here',
  );
  String get ownerName => _t('Имя владельца', 'Owner name');
  String get compareSchedules => _t('Совместные выходные', 'Common days off');

  // Settings
  String get settingsTitle => _t('Настройки', 'Settings');
  String get openSourceBannerTitle => _t('Smena Open Source', 'Smena Open Source');
  String get openSourceBannerSubtitle => _t(
    'Все функции бесплатно, без рекламы и подписок',
    'All features free, no ads, no subscriptions',
  );
  String get sectionExport => _t('Экспорт и данные', 'Export & Data');
  String get sectionAlarms => _t('Будильник', 'Alarms');
  String get sectionAppearance => _t('Оформление', 'Appearance');
  String get sectionCalendar => _t('Календарь', 'Calendar');
  String get sectionBackup => _t('Резервная копия', 'Backup');
  String get sectionAbout => _t('О приложении', 'About');
  String get alarmsEnabled => _t('Будильники смен', 'Shift alarms');
  String get defaultAlarmOffset => _t('Напоминать заранее', 'Default reminder');
  String get theme => _t('Тема', 'Theme');
  String get themeAuto => _t('Авто', 'Auto');
  String get themeOled => _t('OLED Тёмная', 'OLED Dark');
  String get themeLight => _t('Светлая', 'Light');
  String get language => _t('Язык', 'Language');
  String get firstDayOfWeek => _t('Первый день недели', 'First day of week');
  String get timeFormat24h => _t('24-часовой формат', '24-hour format');
  String get showWeekNumbers => _t('Номера недель', 'Week numbers');
  String get showMonthStatsStrip => _t('Сводка за месяц', 'Month stats strip');
  String get showEventDots => _t('Точки событий', 'Event dots');
  String get showHolidayMarkers => _t('Праздничные дни', 'Holiday markers');
  String get currency => _t('Валюта', 'Currency');
  String get haptics => _t('Виброотклик', 'Haptics & clicks');
  String get backupExport => _t('Создать копию (JSON)', 'Export backup (JSON)');
  String get backupRestore => _t('Восстановить из JSON', 'Restore from JSON');
  String get calendarEvents => _t('События календаря', 'Calendar events');
  String get clearAllShifts => _t('Удалить все смены', 'Clear all shifts');
  String get clearAllConfirm => _t(
    'Удалить все смены из календаря? Это действие можно отменить.',
    'Remove all shifts from the calendar? This action can be undone.',
  );

  // Common actions
  String get save => _t('Сохранить', 'Save');
  String get cancel => _t('Отмена', 'Cancel');
  String get delete => _t('Удалить', 'Delete');
  String get edit => _t('Изменить', 'Edit');
  String get add => _t('Добавить', 'Add');
  String get close => _t('Закрыть', 'Close');
  String get apply => _t('Применить', 'Apply');
  String get confirm => _t('Подтвердить', 'Confirm');
  String get none => _t('Нет', 'None');
  String get reset => _t('Сбросить', 'Reset');
  String get all => _t('Все', 'All');
  String get ok => _t('ОК', 'OK');

  // Recurrence
  String recurrenceLabel(String name) => switch (name) {
    'daily' => _t('Каждый день', 'Daily'),
    'weekly' => _t('Каждую неделю', 'Weekly'),
    'monthly' => _t('Каждый месяц', 'Monthly'),
    'yearly' => _t('Каждый год', 'Yearly'),
    _ => _t('Не повторяется', 'Does not repeat'),
  };

  // Weekdays
  static const List<String> _ruWeekdaysShort = [
    'Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс',
  ];
  static const List<String> _enWeekdaysShort = [
    'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su',
  ];
  static const List<String> _ruWeekdaysFull = [
    'Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье',
  ];
  static const List<String> _enWeekdaysFull = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
  ];

  /// [weekday] matches [DateTime.weekday] (`1` = Monday .. `7` = Sunday).
  String weekdayShort(int weekday) {
    final idx = (weekday - 1).clamp(0, 6);
    return isRu ? _ruWeekdaysShort[idx] : _enWeekdaysShort[idx];
  }

  String weekdayFull(int weekday) {
    final idx = (weekday - 1).clamp(0, 6);
    return isRu ? _ruWeekdaysFull[idx] : _enWeekdaysFull[idx];
  }

  List<int> orderedWeekdays(int firstDayOfWeek) {
    return List<int>.generate(7, (i) => ((firstDayOfWeek - 1 + i) % 7) + 1);
  }

  // Months
  static const List<String> _ruMonths = [
    'Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь',
    'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь',
  ];
  static const List<String> _enMonths = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  static const List<String> _ruMonthsGenitive = [
    'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
    'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря',
  ];
  static const List<String> _ruMonthsShort = [
    'янв', 'фев', 'мар', 'апр', 'май', 'июн',
    'июл', 'авг', 'сен', 'окт', 'ноя', 'дек',
  ];
  static const List<String> _enMonthsShort = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  String monthName(int month) {
    final idx = (month - 1).clamp(0, 11);
    return isRu ? _ruMonths[idx] : _enMonths[idx];
  }

  String monthShort(int month) {
    final idx = (month - 1).clamp(0, 11);
    return isRu ? _ruMonthsShort[idx] : _enMonthsShort[idx];
  }

  String formatMonthYear(int year, int month, {bool includeYear = true}) {
    final name = monthName(month);
    return includeYear ? '$name $year' : name;
  }

  String formatMonthYearFromDate(DateTime date, {bool includeYear = true}) =>
      formatMonthYear(date.year, date.month, includeYear: includeYear);

  String formatShortDate(String dateKey) {
    final dt = DateKeyUtils.parseDateKey(dateKey);
    if (isRu) {
      return '${dt.day} ${_ruMonthsGenitive[dt.month - 1]}';
    }
    return '${_enMonthsShort[dt.month - 1]} ${dt.day}';
  }

  String formatFullDate(String dateKey) {
    final dt = DateKeyUtils.parseDateKey(dateKey);
    final wd = weekdayFull(dt.weekday);
    if (isRu) {
      return '$wd, ${dt.day} ${_ruMonthsGenitive[dt.month - 1]} ${dt.year}';
    }
    return '$wd, ${_enMonths[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  String formatDuration(int minutes) {
    final absMin = minutes < 0 ? 0 : minutes;
    final h = absMin ~/ 60;
    final m = absMin % 60;
    if (m == 0) return '$h $hoursShort';
    if (h == 0) return '$m $minutesShort';
    return '$h $hoursShort $m $minutesShort';
  }

  String formatHoursDecimal(double hours) {
    final rounded = (hours - hours.roundToDouble()).abs() < 0.05;
    if (rounded) return '${hours.round()} $hoursShort';
    return '${hours.toStringAsFixed(1)} $hoursShort';
  }

  String formatMoney(double amount, String currencyCode, {int decimals = 0}) {
    final formatter = NumberFormat.currency(
      locale: isRu ? 'ru_RU' : 'en_US',
      symbol: currencySymbol(currencyCode),
      decimalDigits: decimals,
    );
    return formatter.format(amount);
  }

  String shiftHoursSubtitle(int grossMinutes, bool isAllDay) {
    if (isAllDay) return allDay;
    final hours = grossMinutes / 60.0;
    return formatHoursDecimal(hours);
  }
}
