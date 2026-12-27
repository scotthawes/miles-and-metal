enum IntervalKind { warmup, work, recover, cooldown }

enum RunSessionPurpose {
  recovery('recovery'),
  easy('easy'),
  steady('steady'),
  threshold('threshold'),
  vo2max('vo2max'),
  speed('speed'),
  longRun('long_run'),
  marathonPace('marathon_pace'),
  test('test'),
  crossTraining('cross_training'),
  strength('strength'),
  other('other');

  const RunSessionPurpose(this.wire);
  final String wire;

  static RunSessionPurpose? fromWire(Object? raw) {
    if (raw is! String) return null;
    for (final value in values) {
      if (value.wire == raw || value.name == raw) return value;
    }
    return null;
  }
}

enum RacePace {
  easy('easy'),
  steady('steady'),
  threshold('threshold'),
  mp('mp'),
  interval('interval'),
  strides('strides');

  const RacePace(this.wire);
  final String wire;

  static RacePace? fromWire(Object? raw) {
    if (raw is! String) return null;
    for (final value in values) {
      if (value.wire == raw || value.name == raw) return value;
    }
    return null;
  }
}

/// Optional pace/effort target for one step, alongside the existing HR zone.
/// A step may carry a target and/or an HR zone; recovery/cool-down steps need
/// neither.
class StepTarget {
  const StepTarget({this.paceLowSec, this.paceHighSec, this.racePace, this.effort});

  /// Seconds per kilometre. `paceLowSec` is the faster bound.
  final int? paceLowSec;
  final int? paceHighSec;
  final RacePace? racePace;
  final String? effort;

  bool get isEmpty =>
      paceLowSec == null &&
      paceHighSec == null &&
      racePace == null &&
      (effort == null || effort!.trim().isEmpty);

  bool get hasPace => paceLowSec != null || paceHighSec != null;

  StepTarget copyWith({
    int? paceLowSec,
    int? paceHighSec,
    RacePace? racePace,
    String? effort,
    bool clearPace = false,
    bool clearRacePace = false,
    bool clearEffort = false,
  }) =>
      StepTarget(
        paceLowSec: clearPace ? null : (paceLowSec ?? this.paceLowSec),
        paceHighSec: clearPace ? null : (paceHighSec ?? this.paceHighSec),
        racePace: clearRacePace ? null : (racePace ?? this.racePace),
        effort: clearEffort ? null : (effort ?? this.effort),
      );

  Map<String, dynamic> toJson() => {
        if (paceLowSec != null)
          'paceSec': [paceLowSec, paceHighSec ?? paceLowSec],
        if (racePace != null) 'racePace': racePace!.wire,
        if (effort != null && effort!.trim().isNotEmpty) 'effort': effort!.trim(),
      };

  factory StepTarget.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const StepTarget();
    int? low;
    int? high;
    final pace = json['paceSec'] ?? json['pace'];
    if (pace is List && pace.isNotEmpty) {
      low = (pace[0] as num?)?.toInt();
      high = (pace.length > 1 ? pace[1] as num? : null)?.toInt() ?? low;
    } else if (pace is num) {
      low = pace.toInt();
      high = low;
    }
    if (low != null && high != null && low > high) {
      final swap = low;
      low = high;
      high = swap;
    }
    final effortRaw = json['effort'];
    final effort = effortRaw is String && effortRaw.trim().isNotEmpty ? effortRaw.trim() : null;
    return StepTarget(
      paceLowSec: low,
      paceHighSec: high,
      racePace: RacePace.fromWire(json['racePace']),
      effort: effort,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is StepTarget &&
      other.paceLowSec == paceLowSec &&
      other.paceHighSec == paceHighSec &&
      other.racePace == racePace &&
      (other.effort ?? '') == (effort ?? '');

  @override
  int get hashCode => Object.hash(paceLowSec, paceHighSec, racePace, effort ?? '');
}

class IntervalStep {
  const IntervalStep({required this.kind, this.seconds, this.meters, this.zone, this.target})
      : assert(seconds != null || meters != null);

  final IntervalKind kind;
  final int? seconds;
  final int? meters;
  final int? zone;
  final StepTarget? target;

  bool get byDistance => meters != null;

  IntervalStep copyWith({
    IntervalKind? kind,
    int? seconds,
    int? meters,
    int? zone,
    StepTarget? target,
    bool clearZone = false,
    bool clearTarget = false,
  }) =>
      IntervalStep(
        kind: kind ?? this.kind,
        seconds: seconds ?? this.seconds,
        meters: meters ?? this.meters,
        zone: clearZone ? null : (zone ?? this.zone),
        target: clearTarget ? null : (target ?? this.target),
      );

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        if (seconds != null) 'sec': seconds,
        if (meters != null) 'm': meters,
        if (zone != null) 'zone': zone,
        if (target != null && !target!.isEmpty) 'target': target!.toJson(),
      };

  factory IntervalStep.fromJson(Map<String, dynamic> json) => IntervalStep(
        kind: IntervalKind.values.firstWhere(
          (value) => value.name == json['kind'],
          orElse: () => IntervalKind.work,
        ),
        seconds: (json['sec'] as num?)?.toInt(),
        meters: (json['m'] as num?)?.toInt(),
        zone: (json['zone'] as num?)?.toInt(),
        target: json['target'] is Map
            ? StepTarget.fromJson((json['target'] as Map).cast<String, dynamic>())
            : null,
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
    this.purpose,
    this.notes = '',
    this.source,
    this.licence,
  });

  final String id;
  final String name;
  final String sport;
  final List<IntervalBlock> blocks;
  final RunSessionPurpose? purpose;
  final String notes;
  final String? source;
  final String? licence;

  List<IntervalStep> get steps => [
        for (final block in blocks)
          for (var round = 0; round < block.repeat; round++) ...block.steps,
      ];

  int get plannedSec => steps.fold(0, (sum, step) => sum + (step.seconds ?? 0));

  bool get isValid =>
      name.trim().isNotEmpty &&
      steps.isNotEmpty &&
      steps.every((step) => (step.seconds ?? 0) > 0 || (step.meters ?? 0) > 0);

  IntervalTemplate copyWith({
    String? name,
    String? sport,
    List<IntervalBlock>? blocks,
    RunSessionPurpose? purpose,
    String? notes,
    String? source,
    String? licence,
    bool clearPurpose = false,
    bool clearSource = false,
    bool clearLicence = false,
  }) =>
      IntervalTemplate(
        id: id,
        name: name ?? this.name,
        sport: sport ?? this.sport,
        blocks: blocks ?? this.blocks,
        purpose: clearPurpose ? null : (purpose ?? this.purpose),
        notes: notes ?? this.notes,
        source: clearSource ? null : (source ?? this.source),
        licence: clearLicence ? null : (licence ?? this.licence),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (sport != 'run') 'sport': sport,
        'blocks': [for (final block in blocks) block.toJson()],
        if (purpose != null) 'purpose': purpose!.wire,
        if (notes.trim().isNotEmpty) 'notes': notes.trim(),
        if (source != null && source!.trim().isNotEmpty) 'source': source!.trim(),
        if (licence != null && licence!.trim().isNotEmpty) 'licence': licence!.trim(),
      };

  factory IntervalTemplate.fromJson(Map<String, dynamic> json) => IntervalTemplate(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        sport: json['sport'] as String? ?? 'run',
        blocks: [
          for (final block in (json['blocks'] as List?) ?? const [])
            IntervalBlock.fromJson((block as Map).cast<String, dynamic>()),
        ],
        purpose: RunSessionPurpose.fromWire(json['purpose']),
        notes: json['notes'] as String? ?? '',
        source: json['source'] as String?,
        licence: json['licence'] as String?,
      );
}
