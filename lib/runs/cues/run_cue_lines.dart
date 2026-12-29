import '../analysis/zones.dart';
import '../model/run_session.dart';
import '../recorder/hr_tracker.dart';

String splitCueLine({
  required RunSplit split,
  required int number,
  required Iterable<HrSample> samples,
  required ZoneModel model,
  required String Function(int number, String time) plain,
  required String Function(String time, String pace, int hr, int zone) detailed,
  required String Function(int seconds) clock,
}) {
  final time = clock(split.durSec);
  final hr = HrTracker.summarise(samples).avg;
  if (hr == null || split.distM <= 0) return plain(number, time);

  final perKm = split.durSec / (split.distM / 1000);
  if (!perKm.isFinite || perKm <= 0 || perKm > 3600) return plain(number, time);

  final seconds = perKm.round();
  final pace = '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  return detailed(time, pace, hr, model.zoneFor(hr));
}
