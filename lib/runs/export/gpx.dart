import '../model/run_session.dart';

/// How long a heart-rate sample may precede a route point and still be
/// carried onto it. Matches the 10 s pause gap the HR chart already breaks
/// the line on: beyond it the strap was gone, so the point gets no HR rather
/// than a stale beat presented as current.
const _hrCarryMs = 10000;

String runGpx(RunSession run) {
  final name = _escape(run.name.trim().isEmpty ? 'Miles & Metal' : run.name.trim());
  final type = run.sport == RunSport.ride ? 'cycling' : 'running';
  final hr = [...run.hr]..sort((a, b) => a.ms.compareTo(b.ms));
  final hasHr = hr.isNotEmpty;
  final buffer = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln(
      '<gpx version="1.1" creator="${_escape('Miles & Metal')}" '
      'xmlns="http://www.topografix.com/GPX/1/1"'
      '${hasHr ? ' xmlns:gpxtpx="http://www.garmin.com/xmlschemas/TrackPointExtension/v1"' : ''}>',
    )
    ..writeln('  <metadata><name>$name</name><time>${_time(run.start)}</time></metadata>')
    ..writeln('  <trk><name>$name</name><type>$type</type><trkseg>');
  var hrIndex = 0;
  for (final point in run.route) {
    while (hrIndex < hr.length && hr[hrIndex].ms <= point.ms) {
      hrIndex++;
    }
    final sample = hrIndex > 0 ? hr[hrIndex - 1] : null;
    buffer.write('    <trkpt lat="${point.lat.toStringAsFixed(7)}" lon="${point.lon.toStringAsFixed(7)}">');
    final elevation = point.eleM;
    if (elevation != null) buffer.write('<ele>${elevation.toStringAsFixed(1)}</ele>');
    buffer.write('<time>${_time(DateTime.fromMillisecondsSinceEpoch(point.ms, isUtc: true))}</time>');
    if (sample != null && point.ms - sample.ms <= _hrCarryMs) {
      buffer.write(
        '<extensions><gpxtpx:TrackPointExtension><gpxtpx:hr>${sample.bpm}</gpxtpx:hr>'
        '</gpxtpx:TrackPointExtension></extensions>',
      );
    }
    buffer.writeln('</trkpt>');
  }
  buffer
    ..writeln('  </trkseg></trk>')
    ..writeln('</gpx>');
  return buffer.toString();
}

String _time(DateTime at) => at.toUtc().toIso8601String();

String _escape(String value) =>
    value.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
