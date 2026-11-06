import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/cues/cue_engine.dart';
import 'package:gymmane/runs/model/run_session.dart';

void main() {
  test('leaving the band for 19 seconds says nothing', () {
    final cues = CueEngine();

    for (var s = 0; s < 20; s++) {
      expect(cues.band(ms: s * 1000, outside: true, tooFast: false), isNull);
    }
  });

  test('leaving the band for 21 seconds speaks once', () {
    final cues = CueEngine();

    expect(cues.band(ms: 0, outside: true, tooFast: true), isNull);
    expect(cues.band(ms: 21000, outside: true, tooFast: true), Cue.tooFast);
    expect(cues.band(ms: 22000, outside: true, tooFast: true), isNull);
  });

  test('staying outside does not repeat until the cooldown expires', () {
    final cues = CueEngine();

    cues.band(ms: 0, outside: true, tooFast: false);
    expect(cues.band(ms: 20000, outside: true, tooFast: false), Cue.tooSlow);
    expect(cues.band(ms: 50000, outside: true, tooFast: false), isNull);
    expect(cues.band(ms: 81000, outside: true, tooFast: false), Cue.tooSlow);
  });

  test('coming back inside restarts the 20 second clock', () {
    final cues = CueEngine();

    cues.band(ms: 0, outside: true, tooFast: false);
    cues.band(ms: 15000, outside: true, tooFast: false);
    expect(cues.band(ms: 15000, outside: false, tooFast: false), isNull);
    expect(cues.band(ms: 20000, outside: true, tooFast: false), isNull);
    expect(cues.band(ms: 40000, outside: true, tooFast: false), Cue.tooSlow);
  });

  test('a split is announced once even if it is offered twice', () {
    final cues = CueEngine();
    const split = RunSplit(startMs: 0, distM: 1000, durSec: 300);

    expect(cues.split(split: split), Cue.split);
    expect(cues.split(split: split), isNull);
    expect(cues.split(split: const RunSplit(startMs: 300000, distM: 1000, durSec: 305)), Cue.split);
  });
}
