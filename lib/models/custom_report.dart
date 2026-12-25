class CustomReport {
  const CustomReport({
    required this.id,
    required this.name,
    this.jobIds = const [],
    this.templateIds = const [],
    this.showHours = true,
    this.showEarnings = true,
    this.showCount = true,
    this.showOvertime = true,
    this.showBonuses = true,
    this.showUnpaidBreaks = false,
    this.colorValue = 0xFF3E7BFA,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final List<String> jobIds;
  final List<String> templateIds;
  final bool showHours;
  final bool showEarnings;
  final bool showCount;
  final bool showOvertime;
  final bool showBonuses;
  final bool showUnpaidBreaks;
  final int colorValue;
  final int sortOrder;

  CustomReport copyWith({
    String? id,
    String? name,
    List<String>? jobIds,
    List<String>? templateIds,
    bool? showHours,
    bool? showEarnings,
    bool? showCount,
    bool? showOvertime,
    bool? showBonuses,
    bool? showUnpaidBreaks,
    int? colorValue,
    int? sortOrder,
  }) {
    return CustomReport(
      id: id ?? this.id,
      name: name ?? this.name,
      jobIds: jobIds ?? List<String>.from(this.jobIds),
      templateIds: templateIds ?? List<String>.from(this.templateIds),
      showHours: showHours ?? this.showHours,
      showEarnings: showEarnings ?? this.showEarnings,
      showCount: showCount ?? this.showCount,
      showOvertime: showOvertime ?? this.showOvertime,
      showBonuses: showBonuses ?? this.showBonuses,
      showUnpaidBreaks: showUnpaidBreaks ?? this.showUnpaidBreaks,
      colorValue: colorValue ?? this.colorValue,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'jobIds': jobIds,
    'templateIds': templateIds,
    'showHours': showHours,
    'showEarnings': showEarnings,
    'showCount': showCount,
    'showOvertime': showOvertime,
    'showBonuses': showBonuses,
    'showUnpaidBreaks': showUnpaidBreaks,
    'colorValue': colorValue,
    'sortOrder': sortOrder,
  };

  factory CustomReport.fromJson(Map<String, dynamic> json) {
    return CustomReport(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      jobIds: (json['jobIds'] as List?)?.whereType<String>().toList() ?? const [],
      templateIds: (json['templateIds'] as List?)?.whereType<String>().toList() ?? const [],
      showHours: (json['showHours'] as bool?) ?? true,
      showEarnings: (json['showEarnings'] as bool?) ?? true,
      showCount: (json['showCount'] as bool?) ?? true,
      showOvertime: (json['showOvertime'] as bool?) ?? true,
      showBonuses: (json['showBonuses'] as bool?) ?? true,
      showUnpaidBreaks: (json['showUnpaidBreaks'] as bool?) ?? false,
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF3E7BFA,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }
}
