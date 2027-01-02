import '../analysis/splits.dart';
import '../model/run_session.dart';
import '../recorder/cadence_tracker.dart';
import '../recorder/distance.dart';
import '../recorder/hr_tracker.dart';

/// True when [text] looks like a GPX or TCX document (the two run-file
/// formats other apps export). Namespace-tolerant: matches local tag names
/// regardless of prefix.
bool looksLikeRunXml(String text) {
  final head = text.length > 4096 ? text.substring(0, 4096) : text;
  return RegExp(r'<(?:[\w.-]+:)?gpx[\s>]').hasMatch(head) ||
      head.contains('TrainingCenterDatabase') ||
      RegExp(r'<(?:[\w.-]+:)?Activity[\s>]').hasMatch(head);
}

/// Parses GPX/TCX documents into runs. Defensive by construction: points
/// that cannot be read are skipped individually, truncated documents yield
/// their complete prefix, and anything unrecognisable yields no runs.
/// Imported runs carry [RunSource.imported], which the Health Connect
/// write-back guard treats as owned by the source app.
List<RunSession> parseImportedRuns(String xml) {
  if (!looksLikeRunXml(xml)) return const [];
  if (RegExp(r'<(?:[\w.-]+:)?TrainingCenterDatabase[\s>]').hasMatch(xml) ||
      RegExp(r'<(?:[\w.-]+:)?Activity[\s>]').hasMatch(xml)) {
    final run = _parseTcx(xml);
    return run == null ? const [] : [run];
  }
  return _parseGpx(xml);
}

final _tagOpen = RegExp(r'<([\w.-]+:)?([A-Za-z][\w.-]*)((?:\s+[\w:.-]+\s*=\s*"[^"]*")*)\s*/?>');

List<RunSession> _parseGpx(String xml) {
  final trkBlocks = _blocks(xml, 'trk');
  final blocks = trkBlocks.isEmpty ? [xml] : trkBlocks;
  final runs = <RunSession>[];
  for (var i = 0; i < blocks.length; i++) {
    final block = blocks[i];
    final points = <GeoPoint>[];
    final hr = <HrSample>[];
    final cadence = <CadenceSample>[];
    for (final seg in _segments(block, 'trkpt')) {
      final lat = _attr(seg, 'lat');
      final lon = _attr(seg, 'lon');
      final time = _time(_tagText(seg, 'time'));
      if (lat == null || lon == null || time == null) continue;
      final ms = time.millisecondsSinceEpoch;
      final ele = double.tryParse(_tagText(seg, 'ele') ?? '');
      points.add(GeoPoint(lat, lon, ele, ms));
      final bpm = int.tryParse(_tagText(seg, 'hr') ?? '');
      if (bpm != null && bpm > 0) hr.add(HrSample(ms, bpm));
      final spm = int.tryParse(_tagText(seg, 'cad') ?? '');
      if (spm != null && spm > 0) cadence.add(CadenceSample(ms, spm));
    }
    if (points.length < 2) continue;
    final type = _tagText(block, 'type')?.toLowerCase();
    runs.add(_buildRun(
      id: 'imp${points.first.ms}${blocks.length > 1 ? '-${i + 1}' : ''}',
      name: _tagText(block, 'name')?.trim() ?? '',
      sport: type == 'cycling' ? RunSport.ride : RunSport.run,
      route: points,
      hr: hr,
      cadence: cadence,
    ));
  }
  return runs;
}

RunSession? _parseTcx(String xml) {
  final sportMatch = RegExp(r'<(?:[\w.-]+:)?Activity[\s>][^>]*Sport="([^"]+)"').firstMatch(xml);
  final sport = (sportMatch?.group(1) ?? '').toLowerCase().contains('bik') ? RunSport.ride : RunSport.run;

  final points = <GeoPoint>[];
  final hr = <HrSample>[];
  final cadence = <CadenceSample>[];
  final lapStarts = <int>[];
  final lapDist = <double>[];
  final lapSec = <double>[];

  for (final lap in _blocks(xml, 'Lap')) {
    final startTime = _time(_attrText(lap, 'StartTime'));
    lapStarts.add(startTime?.millisecondsSinceEpoch ?? -1);
    lapDist.add(double.tryParse(_tagText(lap, 'DistanceMeters') ?? '') ?? 0);
    lapSec.add(double.tryParse(_tagText(lap, 'TotalTimeSeconds') ?? '') ?? 0);
    for (final seg in _segments(lap, 'Trackpoint')) {
      final lat = double.tryParse(_tagText(seg, 'LatitudeDegrees') ?? '');
      final lon = double.tryParse(_tagText(seg, 'LongitudeDegrees') ?? '');
      final time = _time(_tagText(seg, 'Time'));
      if (lat == null || lon == null || time == null) continue;
      final ms = time.millisecondsSinceEpoch;
      points.add(GeoPoint(lat, lon, null, ms));
      // HR lives in HeartRateBpm/Value; bare Value tags elsewhere are ignored.
      final hrBpm = RegExp(r'<(?:[\w.-]+:)?HeartRateBpm[\s>].*?</(?:[\w.-]+:)?HeartRateBpm>', dotAll: true)
          .firstMatch(seg);
      final hrValue = hrBpm == null ? null : int.tryParse(_tagText(hrBpm.group(0)!, 'Value') ?? '');
      if (hrValue != null && hrValue > 0) hr.add(HrSample(ms, hrValue));
      final spm = int.tryParse(_tagText(seg, 'Cadence') ?? '');
      if (spm != null && spm > 0) cadence.add(CadenceSample(ms, spm));
    }
  }
  if (points.length < 2) return null;

  List<RunSplit>? lapSplits;
  List<RunLap>? laps;
  int? lapMovingSec;
  if (lapStarts.length >= 2 && lapDist.every((d) => d > 0) && lapSec.every((s) => s > 0)) {
    lapSplits = [
      for (var i = 0; i < lapDist.length; i++)
        RunSplit(
          startMs: lapStarts[i] < 0 ? points.first.ms : lapStarts[i],
          distM: lapDist[i].round(),
          durSec: lapSec[i].round(),
        ),
    ];
    laps = [
      for (var i = 1; i < lapStarts.length; i++)
        RunLap(
          startMs: lapStarts[i] < 0 ? points.first.ms : lapStarts[i],
          distM: lapDist.take(i).fold<double>(0, (a, b) => a + b).round(),
          manual: false,
        ),
    ];
    lapMovingSec = lapSec.fold<double>(0, (a, b) => a + b).round();
  }

  return _buildRun(
    id: 'imp${points.first.ms}',
    name: '',
    sport: sport,
    route: points,
    hr: hr,
    cadence: cadence,
    lapSplits: lapSplits,
    laps: laps,
    lapMovingSec: lapMovingSec,
  );
}

RunSession _buildRun({
  required String id,
  required String name,
  required RunSport sport,
  required List<GeoPoint> route,
  required List<HrSample> hr,
  required List<CadenceSample> cadence,
  List<RunSplit>? lapSplits,
  List<RunLap>? laps,
  int? lapMovingSec,
}) {
  final startMs = route.first.ms;
  final endMs = route.last.ms;
  final elapsedSec = ((endMs - startMs) / 1000).round();

  double total = 0;
  var movingMs = 0;
  final builder = SplitBuilder(startMs: startMs);
  for (var i = 0; i < route.length; i++) {
    if (i > 0) {
      final delta = route[i].ms - route[i - 1].ms;
      total += haversineMeters(route[i - 1].lat, route[i - 1].lon, route[i].lat, route[i].lon);
      if (delta > 0 && delta <= 10000) {
        movingMs += delta;
      } else if (delta > 10000) {
        builder.addGap(delta);
      }
    }
    builder.add(totalM: total, ms: route[i].ms);
  }

  final summary = HrTracker.summarise(hr);
  final cadenceSummary = CadenceTracker.summarise(cadence);
  return RunSession(
    id: id,
    start: DateTime.fromMillisecondsSinceEpoch(startMs, isUtc: true),
    end: DateTime.fromMillisecondsSinceEpoch(endMs, isUtc: true),
    sport: sport,
    type: RunType.free,
    name: name,
    elapsedSec: elapsedSec < 0 ? 0 : elapsedSec,
    movingSec: lapMovingSec ?? (movingMs / 1000).round(),
    distanceM: total,
    source: RunSource.imported,
    avgHr: summary.avg,
    maxHr: summary.max,
    avgCadence: cadenceSummary.avg,
    maxCadence: cadenceSummary.max,
    route: route,
    hr: hr,
    cadence: cadence,
    splits: lapSplits ?? builder.splits,
    laps: laps ?? const [],
  );
}

/// Text content of the first `<localName>…</localName>` element in [xml],
/// tolerant of any namespace prefix.
String? _tagText(String xml, String localName) {
  final m =
      RegExp('<(?:[\\w.-]+:)?$localName(?:\\s[^>]*)?>([^<]*)</(?:[\\w.-]+:)?$localName>').firstMatch(xml);
  return m?.group(1)?.trim();
}

DateTime? _time(String? raw) => raw == null ? null : DateTime.tryParse(raw);

double? _attr(String segment, String name) {
  final raw = _attrText(segment, name);
  return raw == null ? null : double.tryParse(raw);
}

String? _attrText(String segment, String name) {
  final open = _tagOpen.firstMatch(segment);
  if (open == null) return null;
  final m = RegExp('(?:^|\\s)$name\\s*=\\s*"([^"]*)"').firstMatch(open.group(0)!);
  return m?.group(1);
}

/// Full XML of every `<localName>…</localName>` element (opening tag
/// included, so attributes like a TCX Lap's `StartTime` survive), in
/// document order.
List<String> _blocks(String xml, String localName) {
  final open = RegExp('<(?:[\\w.-]+:)?$localName(?:\\s[^>]*)?>');
  final close = RegExp('</(?:[\\w.-]+:)?$localName\\s*>');
  final out = <String>[];
  var at = 0;
  while (true) {
    final m = open.firstMatch(xml.substring(at));
    if (m == null) break;
    final bodyStart = at + m.end;
    final c = close.firstMatch(xml.substring(bodyStart));
    if (c == null) break;
    out.add(xml.substring(at + m.start, bodyStart + c.end));
    at = bodyStart + c.end;
  }
  return out;
}

/// Opening-tag-plus-body segments for a repeated element (e.g. every
/// `<trkpt …>…</trkpt>` including its opening tag, for attribute reads).
List<String> _segments(String xml, String localName) {
  final open = RegExp('<(?:[\\w.-]+:)?$localName(?:\\s[^>]*)?>');
  final close = RegExp('</(?:[\\w.-]+:)?$localName\\s*>');
  final out = <String>[];
  var at = 0;
  while (true) {
    final m = open.firstMatch(xml.substring(at));
    if (m == null) break;
    final segStart = at + m.start;
    final c = close.firstMatch(xml.substring(at + m.end));
    final segEnd = c == null ? xml.length : at + m.end + c.end;
    out.add(xml.substring(segStart, segEnd));
    at = segEnd;
  }
  return out;
}
