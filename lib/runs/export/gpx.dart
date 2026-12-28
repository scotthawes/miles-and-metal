import '../model/run_session.dart';

String runGpx(RunSession run) {
  final name = _escape(run.name.trim().isEmpty ? 'Miles & Metal' : run.name.trim());
  final type = run.sport == RunSport.ride ? 'cycling' : 'running';
  final buffer = StringBuffer()
    ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
    ..writeln('<gpx version="1.1" creator="${_escape('Miles & Metal')}" xmlns="http://www.topografix.com/GPX/1/1">')
    ..writeln('  <metadata><name>$name</name><time>${_time(run.start)}</time></metadata>')
    ..writeln('  <trk><name>$name</name><type>$type</type><trkseg>');
  for (final point in run.route) {
    buffer.write('    <trkpt lat="${point.lat.toStringAsFixed(7)}" lon="${point.lon.toStringAsFixed(7)}">');
    final elevation = point.eleM;
    if (elevation != null) buffer.write('<ele>${elevation.toStringAsFixed(1)}</ele>');
    buffer.write('<time>${_time(DateTime.fromMillisecondsSinceEpoch(point.ms, isUtc: true))}</time>');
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
