import 'workout.dart' show numOfOrNull, stringOfOrEmpty;

class RunningShoe {
  const RunningShoe({
    required this.id,
    required this.name,
    this.retired = false,
    this.retireM,
  });

  final String id;
  final String name;
  final bool retired;
  final int? retireM;

  RunningShoe copyWith({
    String? name,
    bool? retired,
    int? retireM,
    bool clearRetireM = false,
  }) => RunningShoe(
    id: id,
    name: name ?? this.name,
    retired: retired ?? this.retired,
    retireM: clearRetireM ? null : (retireM ?? this.retireM),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'n': name,
    if (retired) 'r': true,
    if (retireM != null) 'rm': retireM,
  };

  factory RunningShoe.fromJson(Map<String, dynamic> j) {
    final metres = numOfOrNull(j['rm'])?.toInt();
    return RunningShoe(
      id: stringOfOrEmpty(j['id']),
      name: stringOfOrEmpty(j['n']).trim(),
      retired: j['r'] == true,
      retireM: metres != null && metres > 0 ? metres : null,
    );
  }
}
