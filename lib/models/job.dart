class Job {
  const Job({
    required this.id,
    required this.name,
    required this.colorValue,
    this.currencyCode = 'RUB',
    this.defaultHourlyRate = 0.0,
    this.isVisible = true,
    this.sortOrder = 0,
  });

  final String id;
  final String name;
  final int colorValue;
  final String currencyCode;
  final double defaultHourlyRate;
  final bool isVisible;
  final int sortOrder;

  String get colorHex =>
      '#${(colorValue & 0x00FFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  Job copyWith({
    String? id,
    String? name,
    int? colorValue,
    String? currencyCode,
    double? defaultHourlyRate,
    bool? isVisible,
    int? sortOrder,
  }) {
    return Job(
      id: id ?? this.id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
      currencyCode: currencyCode ?? this.currencyCode,
      defaultHourlyRate: defaultHourlyRate ?? this.defaultHourlyRate,
      isVisible: isVisible ?? this.isVisible,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'colorValue': colorValue,
    'colorHex': colorHex,
    'currencyCode': currencyCode,
    'defaultHourlyRate': defaultHourlyRate,
    'isVisible': isVisible,
    'sortOrder': sortOrder,
  };

  factory Job.fromJson(Map<String, dynamic> json) {
    final rawColor = json['colorValue'];
    int parsedColor = 0xFF3E7BFA;
    if (rawColor is int) {
      parsedColor = rawColor;
    } else if (json['colorHex'] is String) {
      parsedColor = parseHexColor(json['colorHex'] as String, fallback: parsedColor);
    }
    return Job(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      colorValue: parsedColor,
      currencyCode: (json['currencyCode'] as String?) ?? 'RUB',
      defaultHourlyRate: (json['defaultHourlyRate'] as num?)?.toDouble() ?? 0.0,
      isVisible: (json['isVisible'] as bool?) ?? true,
      sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
    );
  }

  static int parseHexColor(String hex, {int fallback = 0xFF3E7BFA}) {
    var clean = hex.trim().replaceFirst('#', '');
    if (clean.length == 6) {
      clean = 'FF$clean';
    }
    if (clean.length != 8) return fallback;
    return int.tryParse(clean, radix: 16) ?? fallback;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Job &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name &&
          colorValue == other.colorValue &&
          currencyCode == other.currencyCode &&
          defaultHourlyRate == other.defaultHourlyRate &&
          isVisible == other.isVisible &&
          sortOrder == other.sortOrder;

  @override
  int get hashCode => Object.hash(
    id,
    name,
    colorValue,
    currencyCode,
    defaultHourlyRate,
    isVisible,
    sortOrder,
  );
}
