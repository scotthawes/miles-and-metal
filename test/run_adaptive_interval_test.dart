import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/runs/recorder/adaptive_interval.dart';

void main() {
  test('a moving runner samples every second', () {
    expect(sampleIntervalFor(3), kMovingSample);
    expect(sampleIntervalFor(0.51), kMovingSample);
  });

  test('a runner at or below the threshold samples every five seconds', () {
    expect(sampleIntervalFor(0.5), kStillSample);
    expect(sampleIntervalFor(0), kStillSample);
    expect(sampleIntervalFor(-1), kStillSample);
  });

  test('an unknown speed keeps the first fix coming quickly', () {
    expect(sampleIntervalFor(null), kMovingSample);
  });
}
