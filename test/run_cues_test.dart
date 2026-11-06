import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/analysis/zones.dart';
import 'package:gymmane/runs/cues/run_cues.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/recorder/run_recorder.dart';

void main() {
  const band = TargetBand(lowBpm: 140, highBpm: 160);

  List<RunCue> cues(
    RunCueRunner runner, {
    RecorderState state = RecorderState.running,
    List<RunSplit> splits = const [],
    int ms = 0,
    int? bpm,
  }) =>
      [
        for (final event in runner.update(
          state: state,
          splits: splits,
          ms: ms,
          bpm: bpm,
          band: band,
        ))
          event.cue,
      ];

  test('starting, pausing and resuming each speak once', () {
    final runner = RunCueRunner();

    expect(cues(runner, state: RecorderState.waitingForFix), isEmpty);
    expect(cues(runner), [RunCue.start]);
    expect(cues(runner), isEmpty);
    expect(cues(runner, state: RecorderState.paused), [RunCue.pause]);
    expect(cues(runner), [RunCue.resume]);
    expect(cues(runner, state: RecorderState.stopped), [RunCue.stop]);
  });

  test('a restored run does not announce the splits it already ran', () {
    const done = RunSplit(startMs: 0, distM: 1000, durSec: 300);
    final runner = RunCueRunner(state: RecorderState.running, splits: 1, started: true);

    expect(cues(runner, splits: const [done]), isEmpty);

    const next = RunSplit(startMs: 300000, distM: 1000, durSec: 310);
    final events = runner.update(
      state: RecorderState.running,
      splits: const [done, next],
      ms: 610000,
      bpm: null,
      band: band,
    );

    expect(events.single.cue, RunCue.split);
    expect(events.single.split, same(next));
  });

  test('a split is announced with the split that closed', () {
    final runner = RunCueRunner();
    cues(runner);
    const split = RunSplit(startMs: 0, distM: 1000, durSec: 300);

    final events = runner.update(
      state: RecorderState.running,
      splits: const [split],
      ms: 300000,
      bpm: null,
      band: band,
    );

    expect(events.single.cue, RunCue.split);
    expect(events.single.split, same(split));
    expect(cues(runner, splits: const [split], ms: 301000), isEmpty);
  });

  test('a band breach waits twenty seconds then respects its cooldown', () {
    final runner = RunCueRunner();
    cues(runner);

    expect(cues(runner, ms: 1000, bpm: 130), isEmpty);
    expect(cues(runner, ms: 20000, bpm: 130), isEmpty);
    expect(cues(runner, ms: 21000, bpm: 130), [RunCue.tooSlow]);
    expect(cues(runner, ms: 40000, bpm: 130), isEmpty);
    expect(cues(runner, ms: 82000, bpm: 130), [RunCue.tooSlow]);
  });

  test('coming back into the band restarts the clock', () {
    final runner = RunCueRunner();
    cues(runner);

    cues(runner, ms: 0, bpm: 130);
    cues(runner, ms: 19000, bpm: 150);
    expect(cues(runner, ms: 20000, bpm: 130), isEmpty);
    expect(cues(runner, ms: 41000, bpm: 130), [RunCue.tooSlow]);
  });

  test('a run with no heart rate never speaks the band', () {
    final runner = RunCueRunner();
    cues(runner);

    for (var s = 0; s < 120; s += 1) {
      expect(cues(runner, ms: s * 1000), isEmpty);
    }
  });
}
