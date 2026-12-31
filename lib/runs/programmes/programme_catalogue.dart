import '../../catalog/program_templates.dart';

enum ProgrammeGoalType { strength, running, hybrid }

enum RunDistanceGoal { generalBase, fiveK, tenK, halfMarathon, marathon }

enum ProgrammeLevel { beginner, intermediate, advanced }

enum EquipmentTier { fullGym, home, bodyweight }

enum ProgrammeFamilyKind { gym, running, hybrid }

/// The default per-session cap when the user has not chosen one in the
/// wizard. The generator treats this exact value as "no explicit cap" for
/// the long-run goal ceilings (see programme_generator).
const int kDefaultMaxSessionMinutes = 75;

/// Inputs for the full programme setup wizard. All fields have safe defaults
/// so partial/empty history can still generate a conservative plan.
class ProgrammeSetup {
  const ProgrammeSetup({
    required this.goalType,
    this.runGoal = RunDistanceGoal.generalBase,
    this.eventDate,
    this.level = ProgrammeLevel.beginner,
    this.recentRaceTimeSec,
    this.recentRaceDistanceKm,
    this.currentWeeklyRunKm = 0,
    this.currentRunDaysPerWeek = 0,
    this.currentLiftDaysPerWeek = 0,
    this.availableWeekdays = const {1, 2, 3, 4, 5, 6, 7},
    this.preferredLongDay,
    this.preferredStrengthDays = const {},
    this.maxSessionMinutes = kDefaultMaxSessionMinutes,
    this.equipment = EquipmentTier.fullGym,
    this.startDate,
    this.familyId,
    this.maintenanceLifts = false,
  });

  final ProgrammeGoalType goalType;
  final RunDistanceGoal runGoal;
  final DateTime? eventDate;
  final ProgrammeLevel level;
  final int? recentRaceTimeSec;
  final double? recentRaceDistanceKm;
  final double currentWeeklyRunKm;
  final int currentRunDaysPerWeek;
  final int currentLiftDaysPerWeek;
  final Set<int> availableWeekdays;
  final int? preferredLongDay;
  final Set<int> preferredStrengthDays;
  final int maxSessionMinutes;
  final EquipmentTier equipment;
  final DateTime? startDate;

  /// Running-goal opt-in: schedule up to two maintenance strength sessions
  /// per week alongside the runs (subject to available-days clamps).
  /// Hybrid goals always include lifts; this flag matters for running
  /// goals, where the default remains run-only.
  final bool maintenanceLifts;

  /// Optional preselected family id; when null the engine uses the top-ranked
  /// family for the goal.
  final String? familyId;

  int? get recentPaceSecPerKm {
    final time = recentRaceTimeSec;
    final dist = recentRaceDistanceKm;
    if (time == null || dist == null || dist <= 0) return null;
    return (time / dist).round();
  }

  Map<String, dynamic> toSetupJson() => {
        'goalType': goalType.name,
        'runGoal': runGoal.name,
        if (eventDate != null) 'eventDate': _dayString(eventDate!),
        'level': level.name,
        if (recentRaceTimeSec != null) 'recentRaceTimeSec': recentRaceTimeSec,
        if (recentRaceDistanceKm != null) 'recentRaceDistanceKm': recentRaceDistanceKm,
        'currentWeeklyRunKm': currentWeeklyRunKm,
        'currentRunDaysPerWeek': currentRunDaysPerWeek,
        'currentLiftDaysPerWeek': currentLiftDaysPerWeek,
        'availableWeekdays': (availableWeekdays.toList()..sort()),
        if (preferredLongDay != null) 'preferredLongDay': preferredLongDay,
        'preferredStrengthDays': (preferredStrengthDays.toList()..sort()),
        'maxSessionMinutes': maxSessionMinutes,
        'equipment': equipment.name,
        if (startDate != null) 'startDate': _dayString(startDate!),
        if (familyId != null) 'familyId': familyId,
      };

  static String _dayString(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// One selectable programme family. Gym families reuse existing gym templates;
/// research families are rule definitions with cited inspiration, not copied
/// coach schedules.
class ProgrammeFamily {
  const ProgrammeFamily({
    required this.id,
    required this.name,
    required this.shortName,
    required this.kind,
    required this.summary,
    required this.description,
    required this.sourceNote,
    required this.defaultWeeks,
    required this.minWeeks,
    required this.maxWeeks,
    this.minDaysPerWeek = 3,
    this.maxDaysPerWeek = 5,
    this.template,
  });

  final String id;
  final String name;
  final String shortName;
  final ProgrammeFamilyKind kind;

  /// One-line card summary; [description] keeps the longer explanation.
  final String summary;
  final String description;
  final String sourceNote;
  final int defaultWeeks;
  final int minWeeks;
  final int maxWeeks;
  final int minDaysPerWeek;
  final int maxDaysPerWeek;
  final ProgramTemplate? template;

  bool get isGym => kind == ProgrammeFamilyKind.gym;
  bool get isHybrid => kind == ProgrammeFamilyKind.hybrid;

  bool appliesTo(ProgrammeGoalType goal) => switch (kind) {
        ProgrammeFamilyKind.gym => goal == ProgrammeGoalType.strength,
        ProgrammeFamilyKind.hybrid => goal == ProgrammeGoalType.hybrid,
        ProgrammeFamilyKind.running =>
          goal == ProgrammeGoalType.running || goal == ProgrammeGoalType.hybrid,
      };
}

class ProgrammeCatalogue {
  ProgrammeCatalogue._();

  static const Map<String, String> _gymSummaries = {
    'fullbody': 'Three balanced full-body sessions.',
    'ppl': 'Push, pull and legs across the week.',
    'arnold': 'Chest/back, shoulders/arms and legs.',
    'upperlower': 'Alternating upper- and lower-body days.',
    'abcd': 'Four focused lifting days.',
    'abcde': 'One body-part focus per session.',
    'stronglifts': 'Squat, bench, deadlift and press.',
    'startingstrength': 'Linear progression on the main lifts.',
    'rr': 'Balanced calisthenics and strength work.',
    'home': 'Bodyweight sessions with no equipment.',
    'gzclp': 'Tiered progression for the main lifts.',
    'phul': 'Power and hypertrophy across four days.',
    'reddit_ppl': 'High-volume push, pull and legs.',
    'ivysaur': 'Beginner progression on the big lifts.',
  };

  static final List<ProgrammeFamily> gymFamilies = [
    for (final template in kProgramTemplates)
      ProgrammeFamily(
        id: 'gym-${template.id}',
        name: template.name,
        shortName: template.name,
        kind: ProgrammeFamilyKind.gym,
        summary: _gymSummaries[template.id] ?? 'A balanced gym template.',
        template: template,
        description:
            '${template.days.length} sessions per week based on the existing ${template.name} gym template, wrapped in accumulation, intensification and deload phases.',
        sourceNote:
            'Existing Soleus gym template "${template.name}". Phases are generated by Soleus rules.',
        defaultWeeks: 8,
        minWeeks: 4,
        maxWeeks: 16,
        minDaysPerWeek: template.days.length,
        maxDaysPerWeek: template.days.length,
      ),
  ];

  static const researchFamilies = [
    ProgrammeFamily(
      id: 'research-3q2l',
      name: '3 Quality Runs + 2 Lifts',
      shortName: '3+2',
      kind: ProgrammeFamilyKind.hybrid,
      summary: 'Best for busy weeks: three key runs plus two lifts.',
      minDaysPerWeek: 5,
      maxDaysPerWeek: 5,
      description:
          'Three key runs (intervals, tempo, long run) plus two strength days per week. Best for time-crunched hybrid athletes.',
      sourceNote:
          'Inspired by FIRST / Run Less, Run Faster (three quality runs + two cross-training days), research note §5.1 and §6. Generated by Soleus rules; not a copied coach schedule.',
      defaultWeeks: 8,
      minWeeks: 4,
      maxWeeks: 20,
    ),
    ProgrammeFamily(
      id: 'research-80-20',
      name: '80/20 Distance + Maintenance Lifts',
      shortName: '80/20',
      kind: ProgrammeFamilyKind.running,
      summary: 'Best for building aerobic volume with mostly easy miles.',
      minDaysPerWeek: 3,
      maxDaysPerWeek: 6,
      description:
          'Mostly easy aerobic running with up to two quality sessions and up to two maintenance strength days (lifts are scheduled for hybrid goals).',
      sourceNote:
          'Inspired by 80/20 Endurance and the research note §1, §5.1 and §6. Generated by Soleus rules; not a copied coach schedule.',
      defaultWeeks: 12,
      minWeeks: 4,
      maxWeeks: 24,
    ),
    ProgrammeFamily(
      id: 'research-2q',
      name: '2Q-Style Performance',
      shortName: '2Q',
      kind: ProgrammeFamilyKind.running,
      summary: 'Best for 5K–10K speed with two focused quality sessions.',
      minDaysPerWeek: 3,
      maxDaysPerWeek: 6,
      description:
          'Two quality sessions per week plus easy volume and a long run, with maintenance lifts for hybrid goals.',
      sourceNote:
          "Inspired by Jack Daniels' Running Formula 2Q structure and the research note §5.1. Generated by Soleus rules; not a copied coach schedule.",
      defaultWeeks: 12,
      minWeeks: 4,
      maxWeeks: 24,
    ),
  ];

  static List<ProgrammeFamily> get all => [...gymFamilies, ...researchFamilies];

  static ProgrammeFamily? byId(String id) {
    for (final family in all) {
      if (family.id == id) return family;
    }
    return null;
  }

  /// Default goal implied by the existing training profile.
  static ProgrammeGoalType suggestGoalForProfile({
    required Set<String> disciplines,
    required String aim,
  }) {
    final lifts = disciplines.contains('lift');
    final runs = disciplines.contains('run') || disciplines.contains('ride');
    if (runs && !lifts) return ProgrammeGoalType.running;
    if (lifts && runs) return ProgrammeGoalType.hybrid;
    if (!lifts && runs) return ProgrammeGoalType.running;
    return ProgrammeGoalType.strength;
  }

  /// Families applicable to a goal, ranked by profile/goal fit.
  static List<ProgrammeFamily> rankedFamilies({
    required ProgrammeGoalType goalType,
    RunDistanceGoal runGoal = RunDistanceGoal.generalBase,
    int? preferredDays,
    EquipmentTier equipment = EquipmentTier.fullGym,
    Set<String>? disciplines,
    String? aim,
  }) {
    final list = [
      for (final family in all)
        if (family.appliesTo(goalType)) family,
    ];
    if (goalType == ProgrammeGoalType.strength) {
      final target = preferredDays ?? 3;
      final order = {for (var i = 0; i < list.length; i++) list[i].id: i};
      list.sort((a, b) {
        final da = (a.template?.days.length ?? target);
        final db = (b.template?.days.length ?? target);
        final diff = (da - target).abs().compareTo((db - target).abs());
        if (diff != 0) return diff;
        return order[a.id]!.compareTo(order[b.id]!);
      });
      return list;
    }
    if (goalType == ProgrammeGoalType.running) {
      final prefer2q = runGoal == RunDistanceGoal.fiveK || runGoal == RunDistanceGoal.tenK;
      final first = prefer2q ? 'research-2q' : 'research-80-20';
      final order = {for (var i = 0; i < list.length; i++) list[i].id: i};
      list.sort((a, b) {
        if (a.id == first && b.id != first) return -1;
        if (b.id == first && a.id != first) return 1;
        return order[a.id]!.compareTo(order[b.id]!);
      });
      return list;
    }
    final order = aim == 'distance'
        ? const {'research-80-20': 0, 'research-2q': 1, 'research-3q2l': 2}
        : const {'research-3q2l': 0, 'research-80-20': 1, 'research-2q': 2};
    list.sort((a, b) => (order[a.id] ?? 99).compareTo(order[b.id] ?? 99));
    return list;
  }

  /// Backwards-friendly alias for callers that just want the applicable list.
  static List<ProgrammeFamily> familiesFor(ProgrammeGoalType goalType) =>
      rankedFamilies(goalType: goalType);
}

String programmeGoalLabel(ProgrammeGoalType type, RunDistanceGoal runGoal) {
  if (type == ProgrammeGoalType.strength) return 'Strength';
  final goal = switch (runGoal) {
    RunDistanceGoal.generalBase => 'Base',
    RunDistanceGoal.fiveK => '5K',
    RunDistanceGoal.tenK => '10K',
    RunDistanceGoal.halfMarathon => 'Half marathon',
    RunDistanceGoal.marathon => 'Marathon',
  };
  return type == ProgrammeGoalType.hybrid ? 'Hybrid $goal' : goal;
}
