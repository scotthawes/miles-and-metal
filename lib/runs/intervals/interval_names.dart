import '../../l10n/l10n.dart';
import 'interval_model.dart';

String intervalKindName(IntervalKind kind) => switch (kind) {
      IntervalKind.warmup => t.setTypeWarmup,
      IntervalKind.work => t.intervalWork,
      IntervalKind.recover => t.intervalRecover,
      IntervalKind.cooldown => t.intervalCooldown,
    };
