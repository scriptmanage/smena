enum EventRecurrence {
  none,
  daily,
  weekly,
  monthly,
  yearly;

  static EventRecurrence fromString(String? value) {
    return switch (value) {
      'daily' => EventRecurrence.daily,
      'weekly' => EventRecurrence.weekly,
      'monthly' => EventRecurrence.monthly,
      'yearly' => EventRecurrence.yearly,
      _ => EventRecurrence.none,
    };
  }
}

class CalendarEvent {
  const CalendarEvent({
    required this.id,
    required this.calendarId,
    required this.title,
    required this.dateKey,
    this.isAllDay = true,
    this.startMinutes = 540,
    this.endMinutes = 600,
    this.recurrence = EventRecurrence.none,
    this.recurrenceEndKey,
    this.reminderMinutes,
    this.notes = '',
    this.location = '',
    this.colorValue = 0xFF3E7BFA,
  });

  final String id;
  final String calendarId;
  final String title;
  final String dateKey;
  final bool isAllDay;
  final int startMinutes;
  final int endMinutes;
  final EventRecurrence recurrence;
  final String? recurrenceEndKey;
  final int? reminderMinutes;
  final String notes;
  final String location;
  final int colorValue;

  CalendarEvent copyWith({
    String? id,
    String? calendarId,
    String? title,
    String? dateKey,
    bool? isAllDay,
    int? startMinutes,
    int? endMinutes,
    EventRecurrence? recurrence,
    String? recurrenceEndKey,
    bool clearRecurrenceEnd = false,
    int? reminderMinutes,
    bool clearReminder = false,
    String? notes,
    String? location,
    int? colorValue,
  }) {
    return CalendarEvent(
      id: id ?? this.id,
      calendarId: calendarId ?? this.calendarId,
      title: title ?? this.title,
      dateKey: dateKey ?? this.dateKey,
      isAllDay: isAllDay ?? this.isAllDay,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      recurrence: recurrence ?? this.recurrence,
      recurrenceEndKey: clearRecurrenceEnd
          ? null
          : (recurrenceEndKey ?? this.recurrenceEndKey),
      reminderMinutes: clearReminder
          ? null
          : (reminderMinutes ?? this.reminderMinutes),
      notes: notes ?? this.notes,
      location: location ?? this.location,
      colorValue: colorValue ?? this.colorValue,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'calendarId': calendarId,
    'title': title,
    'dateKey': dateKey,
    'isAllDay': isAllDay,
    'startMinutes': startMinutes,
    'endMinutes': endMinutes,
    'recurrence': recurrence.name,
    'recurrenceEndKey': recurrenceEndKey,
    'reminderMinutes': reminderMinutes,
    'notes': notes,
    'location': location,
    'colorValue': colorValue,
  };

  factory CalendarEvent.fromJson(Map<String, dynamic> json) {
    return CalendarEvent(
      id: (json['id'] as String?) ?? '',
      calendarId: (json['calendarId'] as String?) ?? 'cal_default',
      title: (json['title'] as String?) ?? '',
      dateKey: (json['dateKey'] as String?) ?? '',
      isAllDay: (json['isAllDay'] as bool?) ?? true,
      startMinutes: ((json['startMinutes'] as num?)?.toInt() ?? 540).clamp(0, 1439),
      endMinutes: ((json['endMinutes'] as num?)?.toInt() ?? 600).clamp(0, 1439),
      recurrence: EventRecurrence.fromString(json['recurrence'] as String?),
      recurrenceEndKey: json['recurrenceEndKey'] as String?,
      reminderMinutes: (json['reminderMinutes'] as num?)?.toInt(),
      notes: (json['notes'] as String?) ?? '',
      location: (json['location'] as String?) ?? '',
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF3E7BFA,
    );
  }
}
