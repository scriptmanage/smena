class RotationPattern {
  const RotationPattern({
    required this.id,
    required this.name,
    required this.jobId,
    required this.steps,
    this.isPreset = false,
    this.description = '',
  });

  final String id;
  final String name;
  final String jobId;

  /// Template IDs per day in the cycle; `null` represents a rest/empty day.
  final List<String?> steps;
  final bool isPreset;
  final String description;

  int get cycleLength => steps.length;

  RotationPattern copyWith({
    String? id,
    String? name,
    String? jobId,
    List<String?>? steps,
    bool? isPreset,
    String? description,
  }) {
    return RotationPattern(
      id: id ?? this.id,
      name: name ?? this.name,
      jobId: jobId ?? this.jobId,
      steps: steps ?? List<String?>.from(this.steps),
      isPreset: isPreset ?? this.isPreset,
      description: description ?? this.description,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'jobId': jobId,
    'steps': steps,
    'isPreset': isPreset,
    'description': description,
  };

  factory RotationPattern.fromJson(Map<String, dynamic> json) {
    final rawSteps = json['steps'];
    final parsedSteps = <String?>[];
    if (rawSteps is List) {
      for (final item in rawSteps) {
        parsedSteps.add(item is String && item.isNotEmpty ? item : null);
      }
    }
    return RotationPattern(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      jobId: (json['jobId'] as String?) ?? '',
      steps: parsedSteps,
      isPreset: (json['isPreset'] as bool?) ?? false,
      description: (json['description'] as String?) ?? '',
    );
  }
}
