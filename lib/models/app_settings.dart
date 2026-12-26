enum AppThemeMode {
  auto,
  oledDark,
  light;

  static AppThemeMode fromString(String? value) {
    return switch (value) {
      'auto' => AppThemeMode.auto,
      'light' => AppThemeMode.light,
      _ => AppThemeMode.oledDark,
    };
  }
}

enum CalendarViewMode {
  month,
  week,
  year,
  agenda;

  static CalendarViewMode fromString(String? value) {
    return switch (value) {
      'week' => CalendarViewMode.week,
      'year' => CalendarViewMode.year,
      'agenda' => CalendarViewMode.agenda,
      _ => CalendarViewMode.month,
    };
  }
}

class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.oledDark,
    this.localeCode = 'ru',
    this.firstDayOfWeek = DateTime.monday,
    this.use24HourFormat = true,
    this.showWeekNumbers = false,
    this.showMonthStatsStrip = true,
    this.showEventDots = true,
    this.showHolidayMarkers = true,
    this.holidayCountries = const ['RU'],
    this.currencyCode = 'RUB',
    this.hapticsAndClicksEnabled = true,
    this.alarmsEnabled = false,
    this.defaultAlarmMinutes = 60,
    this.calendarViewMode = CalendarViewMode.month,
    this.serverUrl = '',
    this.serverApiKey = '',
    this.syncWorkspaceId = '',
    this.syncWorkspaceSecret = '',
    this.autoSyncEnabled = false,
    this.lastSyncedAt,
    this.lastSyncedVersion = 0,
    this.widgetShowSharedSchedules = true,
    this.widgetBackgroundOpacity = 0.92,
  });

  final AppThemeMode themeMode;
  final String localeCode;

  /// `1` = Monday, `6` = Saturday, `7` = Sunday (matches [DateTime.weekday]).
  final int firstDayOfWeek;
  final bool use24HourFormat;
  final bool showWeekNumbers;
  final bool showMonthStatsStrip;
  final bool showEventDots;
  final bool showHolidayMarkers;
  final List<String> holidayCountries;
  final String currencyCode;
  final bool hapticsAndClicksEnabled;
  final bool alarmsEnabled;
  final int defaultAlarmMinutes;
  final CalendarViewMode calendarViewMode;
  final String serverUrl;
  final String serverApiKey;
  final String syncWorkspaceId;
  final String syncWorkspaceSecret;
  final bool autoSyncEnabled;
  final String? lastSyncedAt;
  final int lastSyncedVersion;
  final bool widgetShowSharedSchedules;
  final double widgetBackgroundOpacity;

  bool get isSyncConfigured =>
      serverUrl.trim().isNotEmpty &&
      syncWorkspaceId.trim().isNotEmpty &&
      syncWorkspaceSecret.trim().isNotEmpty;

  AppSettings copyWith({
    AppThemeMode? themeMode,
    String? localeCode,
    int? firstDayOfWeek,
    bool? use24HourFormat,
    bool? showWeekNumbers,
    bool? showMonthStatsStrip,
    bool? showEventDots,
    bool? showHolidayMarkers,
    List<String>? holidayCountries,
    String? currencyCode,
    bool? hapticsAndClicksEnabled,
    bool? alarmsEnabled,
    int? defaultAlarmMinutes,
    CalendarViewMode? calendarViewMode,
    String? serverUrl,
    String? serverApiKey,
    String? syncWorkspaceId,
    String? syncWorkspaceSecret,
    bool? autoSyncEnabled,
    String? lastSyncedAt,
    bool clearLastSyncedAt = false,
    int? lastSyncedVersion,
    bool? widgetShowSharedSchedules,
    double? widgetBackgroundOpacity,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      localeCode: localeCode ?? this.localeCode,
      firstDayOfWeek: firstDayOfWeek ?? this.firstDayOfWeek,
      use24HourFormat: use24HourFormat ?? this.use24HourFormat,
      showWeekNumbers: showWeekNumbers ?? this.showWeekNumbers,
      showMonthStatsStrip: showMonthStatsStrip ?? this.showMonthStatsStrip,
      showEventDots: showEventDots ?? this.showEventDots,
      showHolidayMarkers: showHolidayMarkers ?? this.showHolidayMarkers,
      holidayCountries: holidayCountries ?? List<String>.from(this.holidayCountries),
      currencyCode: currencyCode ?? this.currencyCode,
      hapticsAndClicksEnabled:
          hapticsAndClicksEnabled ?? this.hapticsAndClicksEnabled,
      alarmsEnabled: alarmsEnabled ?? this.alarmsEnabled,
      defaultAlarmMinutes: defaultAlarmMinutes ?? this.defaultAlarmMinutes,
      calendarViewMode: calendarViewMode ?? this.calendarViewMode,
      serverUrl: serverUrl ?? this.serverUrl,
      serverApiKey: serverApiKey ?? this.serverApiKey,
      syncWorkspaceId: syncWorkspaceId ?? this.syncWorkspaceId,
      syncWorkspaceSecret: syncWorkspaceSecret ?? this.syncWorkspaceSecret,
      autoSyncEnabled: autoSyncEnabled ?? this.autoSyncEnabled,
      lastSyncedAt: clearLastSyncedAt ? null : (lastSyncedAt ?? this.lastSyncedAt),
      lastSyncedVersion: lastSyncedVersion ?? this.lastSyncedVersion,
      widgetShowSharedSchedules:
          widgetShowSharedSchedules ?? this.widgetShowSharedSchedules,
      widgetBackgroundOpacity:
          widgetBackgroundOpacity ?? this.widgetBackgroundOpacity,
    );
  }

  Map<String, dynamic> toJson() => {
    'themeMode': themeMode.name,
    'localeCode': localeCode,
    'firstDayOfWeek': firstDayOfWeek,
    'use24HourFormat': use24HourFormat,
    'showWeekNumbers': showWeekNumbers,
    'showMonthStatsStrip': showMonthStatsStrip,
    'showEventDots': showEventDots,
    'showHolidayMarkers': showHolidayMarkers,
    'holidayCountries': holidayCountries,
    'currencyCode': currencyCode,
    'hapticsAndClicksEnabled': hapticsAndClicksEnabled,
    'alarmsEnabled': alarmsEnabled,
    'defaultAlarmMinutes': defaultAlarmMinutes,
    'calendarViewMode': calendarViewMode.name,
    'serverUrl': serverUrl,
    'serverApiKey': serverApiKey,
    'syncWorkspaceId': syncWorkspaceId,
    'syncWorkspaceSecret': syncWorkspaceSecret,
    'autoSyncEnabled': autoSyncEnabled,
    'lastSyncedAt': lastSyncedAt,
    'lastSyncedVersion': lastSyncedVersion,
    'widgetShowSharedSchedules': widgetShowSharedSchedules,
    'widgetBackgroundOpacity': widgetBackgroundOpacity,
  };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    final countriesRaw = json['holidayCountries'];
    final countries = countriesRaw is List
        ? countriesRaw.whereType<String>().toList()
        : const ['RU'];
    final firstDay = (json['firstDayOfWeek'] as num?)?.toInt() ?? DateTime.monday;
    final rawLastSynced = (json['lastSyncedAt'] as String?)?.trim();
    final rawVersion = (json['lastSyncedVersion'] as num?)?.toInt() ?? 0;
    final rawOpacity = (json['widgetBackgroundOpacity'] as num?)?.toDouble() ?? 0.92;
    return AppSettings(
      themeMode: AppThemeMode.fromString(json['themeMode'] as String?),
      localeCode: (json['localeCode'] as String?) == 'en' ? 'en' : 'ru',
      firstDayOfWeek: (firstDay == 1 || firstDay == 6 || firstDay == 7)
          ? firstDay
          : DateTime.monday,
      use24HourFormat: (json['use24HourFormat'] as bool?) ?? true,
      showWeekNumbers: (json['showWeekNumbers'] as bool?) ?? false,
      showMonthStatsStrip: (json['showMonthStatsStrip'] as bool?) ?? true,
      showEventDots: (json['showEventDots'] as bool?) ?? true,
      showHolidayMarkers: (json['showHolidayMarkers'] as bool?) ?? true,
      holidayCountries: countries.isEmpty ? const ['RU'] : countries,
      currencyCode: (json['currencyCode'] as String?) ?? 'RUB',
      hapticsAndClicksEnabled: (json['hapticsAndClicksEnabled'] as bool?) ?? true,
      alarmsEnabled: (json['alarmsEnabled'] as bool?) ?? false,
      defaultAlarmMinutes: (json['defaultAlarmMinutes'] as num?)?.toInt() ?? 60,
      calendarViewMode: CalendarViewMode.fromString(json['calendarViewMode'] as String?),
      serverUrl: (json['serverUrl'] as String?) ?? '',
      serverApiKey: (json['serverApiKey'] as String?) ?? '',
      syncWorkspaceId: (json['syncWorkspaceId'] as String?) ?? '',
      syncWorkspaceSecret: (json['syncWorkspaceSecret'] as String?) ?? '',
      autoSyncEnabled: (json['autoSyncEnabled'] as bool?) ?? false,
      lastSyncedAt: (rawLastSynced != null && rawLastSynced.isNotEmpty)
          ? rawLastSynced
          : null,
      lastSyncedVersion: rawVersion < 0 ? 0 : rawVersion,
      widgetShowSharedSchedules: (json['widgetShowSharedSchedules'] as bool?) ?? true,
      widgetBackgroundOpacity: rawOpacity.clamp(0.0, 1.0),
    );
  }
}
