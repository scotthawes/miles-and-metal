import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/analysis/zones.dart';
import 'package:gymmane/runs/cues/run_cue_lines.dart';
import 'package:gymmane/runs/model/run_session.dart';

void main() {
  const model = ZoneModel(maxHr: 190, restingHr: 50);
  String clock(int seconds) => '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  String plain(int number, String time) => 'plain:$number:$time';
  String detailed(String time, String pace, int hr, int zone) => 'detail:$time:$pace:$hr:$zone';

  String line(RunSplit split, {Iterable<HrSample> samples = const []}) => splitCueLine(
        split: split,
        number: 3,
        samples: samples,
        model: model,
        plain: plain,
        detailed: detailed,
        clock: clock,
      );

  test('a split with heart rate speaks pace, rate and zone', () {
    const split = RunSplit(startMs: 0, distM: 1000, durSec: 300);

    expect(line(split, samples: const [HrSample(0, 140), HrSample(5000, 140)]),
        'detail:5:00:5:00:140:2');
  });

  test('a split without heart rate falls back to time alone', () {
    const split = RunSplit(startMs: 0, distM: 1000, durSec: 300);

    expect(line(split), 'plain:3:5:00');
  });

  test('an impossible pace falls back rather than speaking nonsense', () {
    const split = RunSplit(startMs: 0, distM: 0, durSec: 300);

    expect(line(split, samples: const [HrSample(0, 140)]), 'plain:3:5:00');
  });

  test('a split paced slower than an hour is not spoken as a pace', () {
    const split = RunSplit(startMs: 0, distM: 100, durSec: 400);

    expect(line(split, samples: const [HrSample(0, 140)]), 'plain:3:6:40');
  });
}
