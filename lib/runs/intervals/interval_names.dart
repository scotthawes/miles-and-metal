import '../../l10n/l10n.dart';
import 'interval_model.dart';

String intervalKindName(IntervalKind kind) => switch (kind) {
      IntervalKind.warmup => t.setTypeWarmup,
      IntervalKind.work => t.intervalWork,
      IntervalKind.recover => t.intervalRecover,
      IntervalKind.cooldown => t.intervalCooldown,
    };

String runSessionPurposeName(RunSessionPurpose purpose) => switch (purpose) {
      RunSessionPurpose.recovery => t.recoveryTab,
      RunSessionPurpose.easy => t.restEasyRun,
      RunSessionPurpose.steady => t.runPurposeSteady,
      RunSessionPurpose.threshold => t.runTypeThreshold,
      RunSessionPurpose.vo2max => t.runTypeVo2,
      RunSessionPurpose.speed => t.runPurposeSpeed,
      RunSessionPurpose.longRun => t.runPurposeLong,
      RunSessionPurpose.marathonPace => t.runPurposeMarathonPace,
      RunSessionPurpose.test => t.runPurposeTest,
      RunSessionPurpose.crossTraining => t.runPurposeCrossTraining,
      RunSessionPurpose.strength => t.trainLifting,
      RunSessionPurpose.other => t.equipOther,
    };

String racePaceName(RacePace pace) => switch (pace) {
      RacePace.easy => t.runPaceEasy,
      RacePace.steady => t.runPurposeSteady,
      RacePace.threshold => t.runTypeThreshold,
      RacePace.mp => t.runPaceMp,
      RacePace.interval => t.runPaceInterval,
      RacePace.strides => t.runPaceStrides,
    };

String paceSecLabel(int seconds) {
  final clamped = seconds < 0 ? 0 : seconds;
  final minutes = clamped ~/ 60;
  final rest = clamped % 60;
  return '$minutes:${rest.toString().padLeft(2, '0')}';
}

String stepTargetName(StepTarget? target) {
  if (target == null || target.isEmpty) return '';
  final parts = <String>[];
  if (target.racePace != null) parts.add(racePaceName(target.racePace!));
  if (target.hasPace) {
    final low = target.paceLowSec ?? target.paceHighSec;
    final high = target.paceHighSec ?? target.paceLowSec;
    if (low != null && high != null) {
      final a = paceSecLabel(low);
      final b = paceSecLabel(high);
      parts.add(a == b ? '$a /${t.runKm}' : '$a–$b /${t.runKm}');
    }
  }
  final effort = target.effort?.trim() ?? '';
  if (effort.isNotEmpty) parts.add(effort);
  return parts.join(' · ');
}

String templateTargetSummary(IntervalTemplate template) {
  for (final step in template.steps) {
    final label = stepTargetName(step.target);
    if (label.isNotEmpty) return label;
  }
  return '';
}
