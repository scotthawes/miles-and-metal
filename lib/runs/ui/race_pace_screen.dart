import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../../log/training_log.dart';
import '../../state/fit_state.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../widgets/entrance.dart';
import '../../widgets/sheet_page.dart';
import '../../widgets/timer_panel.dart' show clockLabel;
import '../analysis/race_prediction.dart';
import '../intervals/interval_names.dart';
import '../store/run_store.dart';

String raceDistanceLabel(RaceDistance distance) => switch (distance) {
  RaceDistance.fiveK => t.programmeDistance5k,
  RaceDistance.tenK => t.programmeDistance10k,
  RaceDistance.halfMarathon => t.programmeDistanceHalf,
  RaceDistance.marathon => t.programmeDistanceMarathon,
};

class RacePaceScreen extends StatefulWidget {
  const RacePaceScreen({super.key, this.seed});

  final List<RunSummary>? seed;

  @override
  State<RacePaceScreen> createState() => _RacePaceScreenState();
}

class _RacePaceScreenState extends State<RacePaceScreen> {
  final TextEditingController _goalTime = TextEditingController();
  RaceDistance _goalDistance = RaceDistance.tenK;

  @override
  void dispose() {
    _goalTime.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gc = context.gc;
    return AnimatedBuilder(
      animation: Listenable.merge([fit, TrainingLog.instance]),
      builder: (context, _) {
        final runs = widget.seed ?? TrainingLog.instance.runs;
        final predictions = predictRaces(runs);
        final parsed = parseGoalTimeSec(_goalTime.text);
        final invalid = _goalTime.text.trim().isNotEmpty && (parsed == null || parsed <= 0);
        final goal = parsed == null || parsed <= 0
            ? null
            : goalPaceFor(distanceM: _goalDistance.meters, targetTimeSec: parsed);
        return RiseScope(
          id: 'race-pace',
          child: SheetPage(
            title: t.racePaceTitle,
            eyebrow: t.runsTitle,
            onBack: fit.popRoute,
            children: [
              Rise(index: 0, child: _heading(gc, t.racePacePredictor)),
              const SizedBox(height: 8),
              Rise(index: 1, child: _predictions(gc, predictions)),
              const SizedBox(height: 10),
              Rise(
                index: 2,
                child: Text(
                  t.racePaceDisclaimer,
                  style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary),
                ),
              ),
              const SizedBox(height: 22),
              Rise(index: 3, child: _heading(gc, t.racePaceGoal)),
              const SizedBox(height: 8),
              Rise(index: 4, child: _calculator(gc, goal, invalid)),
            ],
          ),
        );
      },
    );
  }

  Widget _heading(GymColors gc, String label) => Text(
    label.toUpperCase(),
    style: AppTheme.f(10.5, weight: FontWeight.w700, color: gc.textTertiary, letterSpacing: 1.4),
  );

  Widget _predictions(GymColors gc, List<RacePrediction> predictions) {
    if (predictions.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 18),
        decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(22)),
        child: Text(
          t.racePaceNoRuns,
          style: AppTheme.f(14, weight: FontWeight.w600, color: gc.textSecondary),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < predictions.length; i++) ...[
            if (i > 0) Divider(height: 1, color: gc.textTertiary.withValues(alpha: 0.12)),
            _predictionRow(gc, predictions[i]),
          ],
        ],
      ),
    );
  }

  Widget _predictionRow(GymColors gc, RacePrediction prediction) {
    final pace = goalPaceFor(distanceM: prediction.distance.meters, targetTimeSec: prediction.predictedSec);
    final basisDistance = '${(prediction.basisDistanceM / 1000).toStringAsFixed(2)} ${t.runKm}';
    final basisDate = t.longDate(prediction.basisStart.toLocal());
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  raceDistanceLabel(prediction.distance),
                  style: AppTheme.f(15, weight: FontWeight.w700, color: gc.text),
                ),
                const SizedBox(height: 2),
                Text(
                  '${t.racePaceBasis(basisDistance, clockLabel(prediction.basisTimeSec))} · $basisDate',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary),
                ),
                const SizedBox(height: 2),
                Text(
                  t.racePaceRange(clockLabel(prediction.lowSec), clockLabel(prediction.highSec)),
                  style: AppTheme.f(12, weight: FontWeight.w500, color: gc.textTertiary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                clockLabel(prediction.predictedSec),
                style: AppTheme.f(17, weight: FontWeight.w800, color: gc.text),
              ),
              const SizedBox(height: 2),
              Text(
                pace == null ? '—' : '${paceSecLabel(pace.secPerKm)} /${t.runKm}',
                style: AppTheme.f(12, weight: FontWeight.w600, color: gc.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _calculator(GymColors gc, GoalPace? goal, bool invalid) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: gc.bgRaised, borderRadius: BorderRadius.circular(22)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final distance in RaceDistance.values)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _goalDistance = distance),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: _goalDistance == distance ? gc.accent : gc.bg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    raceDistanceLabel(distance),
                    style: AppTheme.f(
                      13,
                      weight: FontWeight.w700,
                      color: _goalDistance == distance ? gc.onEmber : gc.textSecondary,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: gc.bg, borderRadius: BorderRadius.circular(18)),
          child: TextField(
            controller: _goalTime,
            keyboardType: TextInputType.text,
            onChanged: (_) => setState(() {}),
            style: AppTheme.f(16, weight: FontWeight.w700, color: gc.text),
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: t.racePaceTimeHint,
              hintStyle: AppTheme.f(14, weight: FontWeight.w500, color: gc.textTertiary),
            ),
          ),
        ),
        if (invalid) ...[
          const SizedBox(height: 10),
          Text(
            t.racePaceTimeInvalid,
            style: AppTheme.f(13, weight: FontWeight.w600, color: gc.warn),
          ),
        ],
        if (goal != null && !invalid) ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  t.programmeRacePace(paceSecLabel(goal.secPerKm)),
                  style: AppTheme.f(16, weight: FontWeight.w800, color: gc.text),
                ),
              ),
              Text(
                t.racePacePerMile(paceSecLabel(goal.secPerMile)),
                style: AppTheme.f(14, weight: FontWeight.w600, color: gc.textSecondary),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}
