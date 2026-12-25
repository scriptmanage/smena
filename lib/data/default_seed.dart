import '../l10n/smena_l10n.dart';
import '../models/models.dart';

class InitialAppState {
  const InitialAppState({
    required this.jobs,
    required this.templates,
    required this.shiftEntries,
    required this.events,
    required this.calendars,
    required this.rotations,
    required this.reports,
    required this.sharedSchedules,
    required this.settings,
  });

  final List<Job> jobs;
  final List<ShiftTemplate> templates;
  final List<ShiftEntry> shiftEntries;
  final List<CalendarEvent> events;
  final List<ExternalCalendar> calendars;
  final List<RotationPattern> rotations;
  final List<CustomReport> reports;
  final List<SharedSchedule> sharedSchedules;
  final AppSettings settings;
}

abstract final class DefaultSeed {
  static const String defaultJobId = 'job_default';
  static const String dayTemplateId = 'tpl_day';
  static const String nightTemplateId = 'tpl_night';
  static const String vacationTemplateId = 'tpl_vacation';
  static const String defaultCalendarId = 'cal_events';

  static InitialAppState createInitialState({bool seedDemo = true}) {
    final jobs = [
      const Job(
        id: defaultJobId,
        name: 'Моя работа',
        colorValue: 0xFF3E7BFA,
        currencyCode: 'RUB',
        defaultHourlyRate: 0.0,
        isVisible: true,
        sortOrder: 0,
      ),
    ];

    final templates = [
      const ShiftTemplate(
        id: dayTemplateId,
        jobId: defaultJobId,
        name: 'День',
        shortLabel: 'День',
        colorValue: 0xFFFF5C72,
        iconKey: 'sun',
        isAllDay: false,
        startMinutes: 6 * 60 + 30, // 06:30
        endMinutes: 18 * 60 + 30, // 18:30
        unpaidBreakMinutes: 0,
        payType: PayType.hourly,
        sortOrder: 0,
      ),
      const ShiftTemplate(
        id: nightTemplateId,
        jobId: defaultJobId,
        name: 'Ночь',
        shortLabel: 'Ночь',
        colorValue: 0xFF6C8CFF,
        iconKey: 'moon',
        isAllDay: false,
        startMinutes: 18 * 60 + 30, // 18:30
        endMinutes: 6 * 60 + 30, // 06:30 (+1 day)
        unpaidBreakMinutes: 0,
        payType: PayType.hourly,
        sortOrder: 1,
      ),
      const ShiftTemplate(
        id: vacationTemplateId,
        jobId: defaultJobId,
        name: 'Отпуск',
        shortLabel: 'Отпуск',
        colorValue: 0xFFF4AF37,
        iconKey: 'palm',
        isAllDay: true,
        startMinutes: 0,
        endMinutes: 0,
        unpaidBreakMinutes: 0,
        payType: PayType.fixed,
        fixedPay: 0.0,
        sortOrder: 2,
      ),
    ];

    final calendars = [
      const ExternalCalendar(
        id: defaultCalendarId,
        name: 'События',
        colorValue: 0xFF3E7BFA,
        isVisible: true,
      ),
    ];

    final rotations = defaultRotations();

    final shiftEntries = seedDemo ? buildDemoScheduleForCurrentMonth() : <ShiftEntry>[];

    return InitialAppState(
      jobs: jobs,
      templates: templates,
      shiftEntries: shiftEntries,
      events: const [],
      calendars: calendars,
      rotations: rotations,
      reports: const [],
      sharedSchedules: const [],
      settings: const AppSettings(),
    );
  }

  static List<RotationPattern> defaultRotations() {
    const d = dayTemplateId;
    const n = nightTemplateId;
    return const [
      RotationPattern(
        id: 'rot_2_2',
        name: '2/2',
        jobId: defaultJobId,
        steps: [d, d, null, null],
        isPreset: true,
        description: '2 дня работа, 2 дня выходной',
      ),
      RotationPattern(
        id: 'rot_dnrw',
        name: 'День / Ночь / Отсыпной / Выходной',
        jobId: defaultJobId,
        steps: [d, n, null, null],
        isPreset: true,
        description: 'Классический 4-дневный цикл',
      ),
      RotationPattern(
        id: 'rot_1_3',
        name: 'Сутки / трое',
        jobId: defaultJobId,
        steps: [d, null, null, null],
        isPreset: true,
        description: '1 смена, 3 дня отдыха',
      ),
      RotationPattern(
        id: 'rot_4_4',
        name: '4/4',
        jobId: defaultJobId,
        steps: [d, d, d, d, null, null, null, null],
        isPreset: true,
        description: '4 дня работа, 4 дня выходной',
      ),
      RotationPattern(
        id: 'rot_dupont',
        name: 'DuPont',
        jobId: defaultJobId,
        steps: [
          n, n, n, n, null, null, null,
          d, d, d, null, n, n, n,
          null, null, null, d, d, d, d,
          null, null, null, null, null, null, null,
        ],
        isPreset: true,
        description: '28-дневный цикл DuPont',
      ),
      RotationPattern(
        id: 'rot_pitman',
        name: 'Pitman',
        jobId: defaultJobId,
        steps: [
          d, d, null, null, d, d, d,
          null, null, d, d, null, null, null,
        ],
        isPreset: true,
        description: '14-дневный цикл 2-2-3 (день)',
      ),
      RotationPattern(
        id: 'rot_panama',
        name: 'Panama',
        jobId: defaultJobId,
        steps: [
          d, d, null, null, d, d, d,
          null, null, d, d, null, null, null,
          n, n, null, null, n, n, n,
          null, null, n, n, null, null, null,
        ],
        isPreset: true,
        description: '28-дневный цикл с чередованием день/ночь',
      ),
      RotationPattern(
        id: 'rot_2_2_3',
        name: '2-2-3',
        jobId: defaultJobId,
        steps: [
          d, d, null, null, n, n, n,
          null, null, d, d, null, null, null,
        ],
        isPreset: true,
        description: '14-дневный цикл 2-2-3',
      ),
    ];
  }

  /// Subtle sample schedule matching `inspo/Dropped Image.png` rhythm for the
  /// current month so first launch immediately feels alive.
  static List<ShiftEntry> buildDemoScheduleForCurrentMonth({DateTime? referenceDate}) {
    final now = referenceDate ?? DateTime.now();
    final year = now.year;
    final month = now.month;
    final maxDay = DateKeyUtils.daysInMonth(year, month);
    final created = DateTime.now().toUtc();

    final entries = <ShiftEntry>[];
    final plan = <int, String>{
      2: nightTemplateId,
      3: nightTemplateId,
      6: nightTemplateId,
      7: nightTemplateId,
      10: dayTemplateId,
      11: dayTemplateId,
      14: dayTemplateId,
      15: dayTemplateId,
      18: vacationTemplateId,
      19: vacationTemplateId,
      20: vacationTemplateId,
      21: vacationTemplateId,
      22: vacationTemplateId,
      23: vacationTemplateId,
      24: vacationTemplateId,
      26: nightTemplateId,
      27: nightTemplateId,
      30: nightTemplateId,
      31: nightTemplateId,
    };

    var counter = 0;
    for (final entry in plan.entries) {
      if (entry.key > maxDay) continue;
      counter++;
      final key = DateKeyUtils.toDateKey(DateTime.utc(year, month, entry.key));
      entries.add(
        ShiftEntry(
          id: 'demo_${year}_${month}_$counter',
          dateKey: key,
          templateId: entry.value,
          jobId: defaultJobId,
          createdAt: created,
        ),
      );
    }
    return entries;
  }
}
