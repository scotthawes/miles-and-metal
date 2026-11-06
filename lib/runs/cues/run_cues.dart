import '../analysis/zones.dart';
import '../model/run_session.dart';
import '../recorder/run_recorder.dart';
import 'cue_engine.dart';

enum RunCue { start, pause, resume, stop, split, tooFast, tooSlow }

typedef RunCueEvent = ({RunCue cue, RunSplit? split});

class RunCueRunner {
  RunCueRunner({CueEngine? engine, RecorderState? state, int splits = 0, bool started = false})
      : _engine = engine ?? CueEngine(),
        _state = state,
        _splits = splits,
        _started = started;

  final CueEngine _engine;

  RecorderState? _state;
  int _splits;
  bool _started;

  List<RunCueEvent> update({
    required RecorderState state,
    required List<RunSplit> splits,
    required int ms,
    required int? bpm,
    required TargetBand? band,
  }) {
    final events = <RunCueEvent>[];

    if (_state != state) {
      _state = state;
      switch (state) {
        case RecorderState.running:
          events.add((cue: _started ? RunCue.resume : RunCue.start, split: null));
          _started = true;
        case RecorderState.paused:
          events.add((cue: RunCue.pause, split: null));
        case RecorderState.stopped:
          events.add((cue: RunCue.stop, split: null));
        case RecorderState.idle:
        case RecorderState.waitingForFix:
          break;
      }
    }

    if (splits.length > _splits) {
      for (final split in splits.skip(_splits)) {
        if (_engine.split(split: split) != null) {
          events.add((cue: RunCue.split, split: split));
        }
      }
      _splits = splits.length;
    }

    if (band != null && bpm != null) {
      final outside = bpm < band.lowBpm || bpm > band.highBpm;
      final cue = _engine.band(ms: ms, outside: outside, tooFast: bpm > band.highBpm);
      if (cue == Cue.tooFast) events.add((cue: RunCue.tooFast, split: null));
      if (cue == Cue.tooSlow) events.add((cue: RunCue.tooSlow, split: null));
    }

    return events;
  }
}
