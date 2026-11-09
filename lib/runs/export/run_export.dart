import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../model/run_session.dart';
import 'gpx.dart';

String gpxFileName(RunSession run) {
  final raw = run.name.trim().isEmpty ? run.id : run.name.trim();
  final safe = raw.replaceAll(RegExp(r'[^\p{L}\p{N} ._-]', unicode: true), '').trim();
  final base = safe.isEmpty ? 'run' : (safe.length > 40 ? safe.substring(0, 40) : safe);
  return 'gymmane-$base.gpx';
}

Future<void> shareRunGpx(RunSession run) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/${gpxFileName(run)}');
  await file.writeAsString(runGpx(run), flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'application/gpx+xml')],
      subject: 'GymMane',
    ),
  );
}
