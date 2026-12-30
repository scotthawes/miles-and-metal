import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/state/fit_state.dart';

void main() {
  RangeReport report(DateTime from, DateTime to) => RangeReport(
        from: from,
        to: to,
        activities: 0,
        hasStrength: false,
        sets: 0,
        volume: 0,
        minutes: 0,
        activeDays: 0,
        lifts: const [],
        records: const [],
        muscles: const [],
      );

  test('a range spanning spring-forward counts calendar days', () {
    // 2026-03-08 -> 2026-03-10 is 3 calendar days everywhere; in DST zones
    // the local-midnight difference is 47 h and must not truncate to 2.
    // Meaningful under TZ=America/New_York; trivially true in UTC.
    expect(report(DateTime(2026, 3, 8), DateTime(2026, 3, 10)).days, 3);
    expect(report(DateTime(2026, 10, 31), DateTime(2026, 11, 2)).days, 3);
    expect(report(DateTime(2026, 3, 8), DateTime(2026, 3, 8)).days, 1);
  });
}
