import '../../l10n/l10n.dart';
import '../activity_entry.dart';
import '../metrics.dart';
import 'activity_readings.dart';

final class StickerStats {
  StickerStats._({
    required this.timeLabel,
    required this.time,
    required this.loadLabel,
    required this.load,
    required this.detailLabel,
    required this.detail,
    required this.subline,
    required this.footer,
  });

  factory StickerStats.of(ActivityEntry entry, {required String Function(int seconds) clock}) {
    final metrics = SummaryMetrics.of([entry]);
    final seconds = (metrics[ActivityMetric.duration] ?? 0).toInt();
    final distance = metrics[ActivityMetric.distance];
    if (entry.kind == ActivityKind.cardio) {
      final shownDistance = distanceText(distance);
      final pace = paceTextOf(distance, seconds);
      return StickerStats._(
        timeLabel: entry is CardioEntry ? t.runMoving : t.timeCaps,
        time: clock(seconds),
        loadLabel: t.runDistance,
        load: shownDistance,
        detailLabel: t.runPace,
        detail: pace,
        subline: '${clock(seconds)} · $pace',
        footer: '${clock(seconds)} · $shownDistance · $pace',
      );
    }
    final volume = volumeText(metrics[ActivityMetric.volume]);
    final sets = '${(metrics[ActivityMetric.sets] ?? 0).toInt()}';
    return StickerStats._(
      timeLabel: t.timeCaps,
      time: clock(seconds),
      loadLabel: t.volume,
      load: volume,
      detailLabel: t.setsCaps,
      detail: sets,
      subline: '${clock(seconds)} · $sets ${t.setsCaps.toLowerCase()}',
      footer: '${clock(seconds)} · $volume · $sets',
    );
  }

  final String timeLabel;
  final String time;
  final String loadLabel;
  final String load;
  final String detailLabel;
  final String detail;
  final String subline;
  final String footer;
}
