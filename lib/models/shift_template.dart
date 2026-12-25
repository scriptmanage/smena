import 'dart:math' as math;

enum PayType {
  hourly,
  fixed;

  static PayType fromString(String? value) {
    return switch (value) {
      'fixed' => PayType.fixed,
      _ => PayType.hourly,
    };
  }
}

class ShiftTemplate {
  const ShiftTemplate({
    required this.id,
    required this.jobId,
    required this.name,
    String? shortLabel,
    required this.colorValue,
    this.iconKey = 'sun',
    this.isAllDay = false,
    this.startMinutes = 390,
    this.endMinutes = 1110,
    this.unpaidBreakMinutes = 0,
    this.payType = PayType.hourly,
    this.hourlyRate,
    this.fixedPay = 0.0,
    this.overtimeMultiplier = 1.5,
    this.bonusPerShift = 0.0,
    this.alarmOffsetMinutes,
    this.notes = '',
    this.location = '',
    this.sortOrder = 0,
    this.isArchived = false,
  }) : shortLabel = shortLabel ?? name;

  final String id;
  final String jobId;
  final String name;
  final String shortLabel;
  final int colorValue;
  final String iconKey;
  final bool isAllDay;
  final int startMinutes;
  final int endMinutes;
  final int unpaidBreakMinutes;
  final PayType payType;
  final double? hourlyRate;
  final double fixedPay;
  final double overtimeMultiplier;
  final double bonusPerShift;
  final int? alarmOffsetMinutes;
  final String notes;
  final String location;
  final int sortOrder;
  final bool isArchived;

  bool get isOvernight => !isAllDay && endMinutes <= startMinutes;

  int get grossMinutes {
    if (isAllDay) return 0;
    final start = startMinutes.clamp(0, 1439);
    final end = endMinutes.clamp(0, 1439);
    if (end <= start) {
      return (1440 - start) + end;
    }
    return end - start;
  }

  int get netMinutes {
    if (isAllDay) return 0;
    return math.max(0, grossMinutes - math.max(0, unpaidBreakMinutes));
  }

  double get grossHours => grossMinutes / 60.0;

  double get netHours => netMinutes / 60.0;

  String formattedTimeRange(bool use24h, {String allDayLabel = 'All day'}) {
    if (isAllDay) return allDayLabel;
    return '${formatMinutesOfDay(startMinutes, use24h)} - ${formatMinutesOfDay(endMinutes, use24h)}';
  }

  double estimatedBasePay(double jobRate) {
    if (payType == PayType.fixed) return fixedPay;
    if (isAllDay) return 0.0;
    final rate = hourlyRate ?? jobRate;
    return netHours * rate;
  }

  static String formatMinutesOfDay(int minutes, bool use24h) {
    final normalized = ((minutes % 1440) + 1440) % 1440;
    final h = normalized ~/ 60;
    final m = normalized % 60;
    final mm = m.toString().padLeft(2, '0');
    if (use24h) {
      return '${h.toString().padLeft(2, '0')}:$mm';
    }
    final period = h < 12 ? 'AM' : 'PM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:$mm $period';
  }

  ShiftTemplate copyWith({
    String? id,
    String? jobId,
    String? name,
    String? shortLabel,
    int? colorValue,
    String? iconKey,
    bool? isAllDay,
    int? startMinutes,
    int? endMinutes,
    int? unpaidBreakMinutes,
    PayType? payType,
    double? hourlyRate,
    bool clearHourlyRate = false,
    double? fixedPay,
    double? overtimeMultiplier,
    double? bonusPerShift,
    int? alarmOffsetMinutes,
    bool clearAlarmOffset = false,
    String? notes,
    String? location,
    int? sortOrder,
    bool? isArchived,
  }) {
    return ShiftTemplate(
      id: id ?? this.id,
      jobId: jobId ?? this.jobId,
      name: name ?? this.name,
      shortLabel: shortLabel ?? this.shortLabel,
      colorValue: colorValue ?? this.colorValue,
      iconKey: iconKey ?? this.iconKey,
      isAllDay: isAllDay ?? this.isAllDay,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
      unpaidBreakMinutes: unpaidBreakMinutes ?? this.unpaidBreakMinutes,
      payType: payType ?? this.payType,
      hourlyRate: clearHourlyRate ? null : (hourlyRate ?? this.hourlyRate),
      fixedPay: fixedPay ?? this.fixedPay,
      overtimeMultiplier: overtimeMultiplier ?? this.overtimeMultiplier,
      bonusPerShift: bonusPerShift ?? this.bonusPerShift,
      alarmOffsetMinutes: clearAlarmOffset
          ? null
          : (alarmOffsetMinutes ?? this.alarmOffsetMinutes),
      notes: notes ?? this.notes,
      location: location ?? this.location,
      sortOrder: sortOrder ?? this.sortOrder,
      isArchived: isArchived ?? this.isArchived,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'jobId': jobId,
    'name': name,
    'shortLabel': shortLabel,
    'colorValue': colorValue,
    'iconKey': iconKey,
    'isAllDay': isAllDay,
    'startMinutes': startMinutes,
    'endMinutes': endMinutes,
    'unpaidBreakMinutes': unpaidBreakMinutes,
    'payType': payType.name,
    'hourlyRate': hourlyRate,
    'fixedPay': fixedPay,
    'overtimeMultiplier': overtimeMultiplier,
    'bonusPerShift': bonusPerShift,
    'alarmOffsetMinutes': alarmOffsetMinutes,
    'notes': notes,
    'location': location,
    'sortOrder': sortOrder,
    'isArchived': isArchived,
  };

  factory ShiftTemplate.fromJson(Map<String, dynamic> json) {
    final name = (json['name'] as String?) ?? '';
    return ShiftTemplate(
      id: (json['id'] as String?) ?? '',
      jobId: (json['jobId'] as String?) ?? '',
      name: name,
      shortLabel: (json['shortLabel'] as String?) ?? name,
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFFFF5C72,
      iconKey: (json['iconKey'] as String?) ?? 'sun',
      isAllDay: (json['isAllDay'] as bool?) ?? false,
      startMinutes: ((json['startMinutes'] as num?)?.toInt() ?? 390).clamp(0, 1439),
      endMinutes: ((json['endMinutes'] as num?)?.toInt() ?? 1110).clamp(0, 1439),
      unpaidBreakMinutes: math.max(0, (json['unpaidBreakMinutes'] as num?)?.toInt() ?? 0),
      payType: PayType.fromString(json['payType'] as String?),
      hourlyRate: (json['hourlyRate'] as num?)?.toDouble(),
      fixedPay: (json['fixedPay'] as num?)?.toDouble() ?? 0.0,
      overtimeMultiplier: (json['overtimeMultiplier'] as num?)?.toDouble() ?? 1.5,
      bonusPerShift: (json['bonusPerShift'] as num?)?.toDouble() ?? 0.0,
      alarmOffsetMinutes: (json['alarmOffsetMinutes'] as num?)?.toInt(),
      notes: (json['notes'] as String?) ?? '',
      location: (json['location'] as String?) ?? '',
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
      isArchived: (json['isArchived'] as bool?) ?? false,
    );
  }
}
