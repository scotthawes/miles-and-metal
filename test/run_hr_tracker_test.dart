import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/analysis/zones.dart';
import 'package:gymmane/runs/model/run_session.dart';
import 'package:gymmane/runs/recorder/hr_tracker.dart';

void main() {
  test('average and max come from the samples that arrived', () {
    final tracker = HrTracker()..addAll(const [HrSample(0, 120), HrSample(1000, 150), HrSample(2000, 132)]);

    expect(tracker.avgHr, 134);
    expect(tracker.maxHr, 150);
  });

  test('impossible readings are dropped, not averaged in', () {
    final tracker = HrTracker()..addAll(const [HrSample(0, 0), HrSample(1000, 300), HrSample(2000, 141)]);

    expect(tracker.samples.map((s) => s.bpm), [141]);
    expect(tracker.avgHr, 141);
  });

  test('a repeated or backwards timestamp is ignored', () {
    final tracker = HrTracker()
      ..addAll(const [HrSample(2000, 120), HrSample(2000, 160), HrSample(1000, 180)]);

    expect(tracker.samples.map((s) => s.bpm), [120]);
  });

  test('an empty tracker has no average and no max', () {
    final tracker = HrTracker();

    expect(tracker.avgHr, isNull);
    expect(tracker.maxHr, isNull);
    expect(HrTracker.summarise(const []), (avg: null, max: null));
  });

  test('a gap in the stream is reported and is not counted as zone time', () {
    final tracker = HrTracker()
      ..addAll(const [HrSample(0, 140), HrSample(5000, 140), HrSample(70000, 140), HrSample(75000, 140)]);

    expect(tracker.gaps, 1);
    expect(tracker.zoneTime(const ZoneModel(maxHr: 190, restingHr: 60)), [0, 10, 0, 0, 0]);
  });

  test('between keeps only the samples inside the run window', () {
    final tracker = HrTracker()..addAll(const [HrSample(500, 100), HrSample(2000, 120), HrSample(9000, 130)]);

    expect(tracker.between(1000, 5000).map((s) => s.bpm), [120]);
  });
}
