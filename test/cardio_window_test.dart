import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/log/ui/cardio_progress.dart';

void main() {
  test('the 30-day window is aligned to local midnights across DST', () {
    // 2026-03-10 in America/New_York: the window end (Mar 11 00:00 EDT) minus
    // 30*24 h lands at 01:00 EST on Feb 9; calendar arithmetic stays midnight.
    final w = cardioWindow(DateTime(2026, 3, 10, 15, 30));
    expect(w.end, DateTime(2026, 3, 11));
    expect(w.start, DateTime(2026, 2, 9));
    expect(w.start.hour, 0);
  });

  test('month boundaries roll over by calendar', () {
    final w = cardioWindow(DateTime(2026, 1, 5, 9));
    expect(w.end, DateTime(2026, 1, 6));
    expect(w.start, DateTime(2025, 12, 7));
  });
}
