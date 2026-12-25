class ShiftEntry {
  const ShiftEntry({
    required this.id,
    required this.dateKey,
    required this.templateId,
    required this.jobId,
    this.customStartMinutes,
    this.customEndMinutes,
    this.customUnpaidBreakMinutes,
    this.overtimeMinutes = 0,
    this.extraPay = 0.0,
    this.notes = '',
    this.location = '',
    required this.createdAt,
  });

  final String id;

  /// Strictly formatted as `"YYYY-MM-DD"`.
  final String dateKey;
  final String templateId;
  final String jobId;
  final int? customStartMinutes;
  final int? customEndMinutes;
  final int? customUnpaidBreakMinutes;
  final int overtimeMinutes;
  final double extraPay;
  final String notes;
  final String location;
  final DateTime createdAt;

  ShiftEntry copyWith({
    String? id,
    String? dateKey,
    String? templateId,
    String? jobId,
    int? customStartMinutes,
    bool clearCustomStart = false,
    int? customEndMinutes,
    bool clearCustomEnd = false,
    int? customUnpaidBreakMinutes,
    bool clearCustomBreak = false,
    int? overtimeMinutes,
    double? extraPay,
    String? notes,
    String? location,
    DateTime? createdAt,
  }) {
    return ShiftEntry(
      id: id ?? this.id,
      dateKey: dateKey ?? this.dateKey,
      templateId: templateId ?? this.templateId,
      jobId: jobId ?? this.jobId,
      customStartMinutes: clearCustomStart
          ? null
          : (customStartMinutes ?? this.customStartMinutes),
      customEndMinutes: clearCustomEnd
          ? null
          : (customEndMinutes ?? this.customEndMinutes),
      customUnpaidBreakMinutes: clearCustomBreak
          ? null
          : (customUnpaidBreakMinutes ?? this.customUnpaidBreakMinutes),
      overtimeMinutes: overtimeMinutes ?? this.overtimeMinutes,
      extraPay: extraPay ?? this.extraPay,
      notes: notes ?? this.notes,
      location: location ?? this.location,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'dateKey': dateKey,
    'templateId': templateId,
    'jobId': jobId,
    'customStartMinutes': customStartMinutes,
    'customEndMinutes': customEndMinutes,
    'customUnpaidBreakMinutes': customUnpaidBreakMinutes,
    'overtimeMinutes': overtimeMinutes,
    'extraPay': extraPay,
    'notes': notes,
    'location': location,
    'createdAt': createdAt.toUtc().toIso8601String(),
  };

  factory ShiftEntry.fromJson(Map<String, dynamic> json) {
    final createdRaw = json['createdAt'] as String?;
    return ShiftEntry(
      id: (json['id'] as String?) ?? '',
      dateKey: (json['dateKey'] as String?) ?? '',
      templateId: (json['templateId'] as String?) ?? '',
      jobId: (json['jobId'] as String?) ?? '',
      customStartMinutes: (json['customStartMinutes'] as num?)?.toInt(),
      customEndMinutes: (json['customEndMinutes'] as num?)?.toInt(),
      customUnpaidBreakMinutes: (json['customUnpaidBreakMinutes'] as num?)?.toInt(),
      overtimeMinutes: (json['overtimeMinutes'] as num?)?.toInt() ?? 0,
      extraPay: (json['extraPay'] as num?)?.toDouble() ?? 0.0,
      notes: (json['notes'] as String?) ?? '',
      location: (json['location'] as String?) ?? '',
      createdAt: createdRaw != null
          ? (DateTime.tryParse(createdRaw)?.toUtc() ?? DateTime.now().toUtc())
          : DateTime.now().toUtc(),
    );
  }
}
