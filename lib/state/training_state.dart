part of 'fit_state.dart';

mixin TrainingProfile on FitCore {
  static const disciplineIds = ['lift', 'run', 'ride'];
  static const aims = ['strength', 'distance', 'both', 'health'];

  final Set<String> disciplines = {'lift'};
  String aim = 'strength';

  bool get trainsLift => disciplines.contains('lift');

  bool get trainsDistance => disciplines.contains('run') || disciplines.contains('ride');

  bool get leadsWithDistance => aim == 'distance' && trainsDistance;

  bool get leadsWithStrength => aim == 'strength' && trainsLift;

  bool get leadsWithBoth => aim == 'both' && trainsLift && trainsDistance;

  bool get leadsWithHealth => aim == 'health';

  bool get showsStrength => trainsLift && aim != 'distance';

  bool get showsDistance => trainsDistance && aim != 'strength';

  String get aimName => switch (aim) {
    'distance' => t.trainAimDistance,
    'both' => t.trainAimBoth,
    'health' => t.trainAimHealth,
    _ => t.trainAimStrength,
  };

  String get profileName => [
    if (trainsLift) t.trainLifting,
    if (disciplines.contains('run')) t.trainRunning,
    if (disciplines.contains('ride')) t.trainCycling,
  ].join(' · ');

  void toggleDiscipline(String id) {
    if (!disciplineIds.contains(id)) return;
    if (disciplines.remove(id)) {
      if (disciplines.isEmpty) disciplines.add(id);
    } else {
      disciplines.add(id);
    }
    fitAimToActivities();
    _persist();
    notifyListeners();
  }

  void setAim(String value) {
    if (!aims.contains(value)) return;
    aim = value;
    fitAimToActivities();
    _persist();
    notifyListeners();
  }

  void fitAimToActivities() {
    if (aim == 'distance' && !trainsDistance) {
      aim = trainsLift ? 'strength' : 'health';
    } else if (aim == 'strength' && !trainsLift) {
      aim = trainsDistance ? 'distance' : 'health';
    } else if (aim == 'both' && !(trainsLift && trainsDistance)) {
      aim = trainsLift ? 'strength' : (trainsDistance ? 'distance' : 'health');
    }
  }
}
