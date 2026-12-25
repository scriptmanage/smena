class SharedScheduleEntry {
  const SharedScheduleEntry({
    required this.dateKey,
    required this.label,
    required this.colorValue,
    this.isAllDay = false,
    this.startMinutes = 0,
    this.endMinutes = 0,
  });

  final String dateKey;
  final String label;
  final int colorValue;
  final bool isAllDay;
  final int startMinutes;
  final int endMinutes;

  SharedScheduleEntry copyWith({
    String? dateKey,
    String? label,
    int? colorValue,
    bool? isAllDay,
    int? startMinutes,
    int? endMinutes,
  }) {
    return SharedScheduleEntry(
      dateKey: dateKey ?? this.dateKey,
      label: label ?? this.label,
      colorValue: colorValue ?? this.colorValue,
      isAllDay: isAllDay ?? this.isAllDay,
      startMinutes: startMinutes ?? this.startMinutes,
      endMinutes: endMinutes ?? this.endMinutes,
    );
  }

  Map<String, dynamic> toJson() => {
    'dateKey': dateKey,
    'label': label,
    'colorValue': colorValue,
    'isAllDay': isAllDay,
    'startMinutes': startMinutes,
    'endMinutes': endMinutes,
  };

  factory SharedScheduleEntry.fromJson(Map<String, dynamic> json) {
    return SharedScheduleEntry(
      dateKey: (json['dateKey'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF6C8CFF,
      isAllDay: (json['isAllDay'] as bool?) ?? false,
      startMinutes: (json['startMinutes'] as num?)?.toInt() ?? 0,
      endMinutes: (json['endMinutes'] as num?)?.toInt() ?? 0,
    );
  }
}

class SharedSchedule {
  const SharedSchedule({
    required this.id,
    required this.ownerName,
    this.avatarColorValue = 0xFF6C8CFF,
    this.isVisible = true,
    required this.importedAt,
    this.entries = const [],
  });

  final String id;
  final String ownerName;
  final int avatarColorValue;
  final bool isVisible;
  final DateTime importedAt;
  final List<SharedScheduleEntry> entries;

  SharedSchedule copyWith({
    String? id,
    String? ownerName,
    int? avatarColorValue,
    bool? isVisible,
    DateTime? importedAt,
    List<SharedScheduleEntry>? entries,
  }) {
    return SharedSchedule(
      id: id ?? this.id,
      ownerName: ownerName ?? this.ownerName,
      avatarColorValue: avatarColorValue ?? this.avatarColorValue,
      isVisible: isVisible ?? this.isVisible,
      importedAt: importedAt ?? this.importedAt,
      entries: entries ?? List<SharedScheduleEntry>.from(this.entries),
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'ownerName': ownerName,
    'avatarColorValue': avatarColorValue,
    'isVisible': isVisible,
    'importedAt': importedAt.toUtc().toIso8601String(),
    'entries': entries.map((e) => e.toJson()).toList(),
  };

  factory SharedSchedule.fromJson(Map<String, dynamic> json) {
    final rawEntries = json['entries'];
    final parsedEntries = <SharedScheduleEntry>[];
    if (rawEntries is List) {
      for (final item in rawEntries) {
        if (item is Map<String, dynamic>) {
          parsedEntries.add(SharedScheduleEntry.fromJson(item));
        } else if (item is Map) {
          parsedEntries.add(
            SharedScheduleEntry.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    final importedRaw = json['importedAt'] as String?;
    return SharedSchedule(
      id: (json['id'] as String?) ?? '',
      ownerName: (json['ownerName'] as String?) ?? '',
      avatarColorValue: (json['avatarColorValue'] as num?)?.toInt() ?? 0xFF6C8CFF,
      isVisible: (json['isVisible'] as bool?) ?? true,
      importedAt: importedRaw != null
          ? (DateTime.tryParse(importedRaw)?.toUtc() ?? DateTime.now().toUtc())
          : DateTime.now().toUtc(),
      entries: parsedEntries,
    );
  }
}

class ExternalCalendar {
  const ExternalCalendar({
    required this.id,
    required this.name,
    this.colorValue = 0xFF3E7BFA,
    this.isVisible = true,
  });

  final String id;
  final String name;
  final int colorValue;
  final bool isVisible;

  ExternalCalendar copyWith({
    String? id,
    String? name,
    int? colorValue,
    bool? isVisible,
  }) {
    return ExternalCalendar(
      id: id ?? this.id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
      isVisible: isVisible ?? this.isVisible,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'colorValue': colorValue,
    'isVisible': isVisible,
  };

  factory ExternalCalendar.fromJson(Map<String, dynamic> json) {
    return ExternalCalendar(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      colorValue: (json['colorValue'] as num?)?.toInt() ?? 0xFF3E7BFA,
      isVisible: (json['isVisible'] as bool?) ?? true,
    );
  }
}
