enum IntervalKind { warmup, work, recover, cooldown }

class IntervalStep {
  const IntervalStep({required this.kind, this.seconds, this.meters, this.zone})
      : assert(seconds != null || meters != null);

  final IntervalKind kind;
  final int? seconds;
  final int? meters;
  final int? zone;

  bool get byDistance => meters != null;

  IntervalStep copyWith({IntervalKind? kind, int? seconds, int? meters, int? zone}) => IntervalStep(
        kind: kind ?? this.kind,
        seconds: seconds ?? this.seconds,
        meters: meters ?? this.meters,
        zone: zone ?? this.zone,
      );

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        if (seconds != null) 'sec': seconds,
        if (meters != null) 'm': meters,
        if (zone != null) 'zone': zone,
      };

  factory IntervalStep.fromJson(Map<String, dynamic> json) => IntervalStep(
        kind: IntervalKind.values.firstWhere(
          (value) => value.name == json['kind'],
          orElse: () => IntervalKind.work,
        ),
        seconds: (json['sec'] as num?)?.toInt(),
        meters: (json['m'] as num?)?.toInt(),
        zone: (json['zone'] as num?)?.toInt(),
      );
}

class IntervalBlock {
  const IntervalBlock({this.repeat = 1, required this.steps});

  final int repeat;
  final List<IntervalStep> steps;

  IntervalBlock copyWith({int? repeat, List<IntervalStep>? steps}) =>
      IntervalBlock(repeat: repeat ?? this.repeat, steps: steps ?? this.steps);

  Map<String, dynamic> toJson() => {
        'repeat': repeat,
        'steps': [for (final step in steps) step.toJson()],
      };

  factory IntervalBlock.fromJson(Map<String, dynamic> json) => IntervalBlock(
        repeat: ((json['repeat'] as num?)?.toInt() ?? 1).clamp(1, 50),
        steps: [
          for (final step in (json['steps'] as List?) ?? const [])
            IntervalStep.fromJson((step as Map).cast<String, dynamic>()),
        ],
      );
}

class IntervalTemplate {
  const IntervalTemplate({
    required this.id,
    this.name = '',
    this.sport = 'run',
    this.blocks = const [],
  });

  final String id;
  final String name;
  final String sport;
  final List<IntervalBlock> blocks;

  List<IntervalStep> get steps => [
        for (final block in blocks)
          for (var round = 0; round < block.repeat; round++) ...block.steps,
      ];

  int get plannedSec => steps.fold(0, (sum, step) => sum + (step.seconds ?? 0));

  bool get isValid =>
      name.trim().isNotEmpty &&
      steps.isNotEmpty &&
      steps.every((step) => (step.seconds ?? 0) > 0 || (step.meters ?? 0) > 0);

  IntervalTemplate copyWith({String? name, String? sport, List<IntervalBlock>? blocks}) =>
      IntervalTemplate(
        id: id,
        name: name ?? this.name,
        sport: sport ?? this.sport,
        blocks: blocks ?? this.blocks,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sport': sport,
        'blocks': [for (final block in blocks) block.toJson()],
      };

  factory IntervalTemplate.fromJson(Map<String, dynamic> json) => IntervalTemplate(
        id: json['id'] as String,
        name: json['name'] as String? ?? '',
        sport: json['sport'] as String? ?? 'run',
        blocks: [
          for (final block in (json['blocks'] as List?) ?? const [])
            IntervalBlock.fromJson((block as Map).cast<String, dynamic>()),
        ],
      );
}
