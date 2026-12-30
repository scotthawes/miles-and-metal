import 'dart:io';

import '../../services/fit_export.dart' show runFit;

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../model/run_session.dart';
import 'gpx.dart';

String _fileBase(RunSession run) {
  final raw = run.name.trim().isEmpty ? run.id : run.name.trim();
  final safe = raw.replaceAll(RegExp(r'[^\p{L}\p{N} ._-]', unicode: true), '').trim();
  return safe.isEmpty ? 'run' : (safe.length > 40 ? safe.substring(0, 40) : safe);
}

String gpxFileName(RunSession run) => 'miles-metal-${_fileBase(run)}.gpx';

String fitFileName(RunSession run) => 'miles-metal-${_fileBase(run)}.fit';

Future<void> shareRunGpx(RunSession run) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/${gpxFileName(run)}');
  await file.writeAsString(runGpx(run), flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'application/gpx+xml')],
      subject: 'Soleus',
    ),
  );
}

Future<void> shareRunFit(RunSession run) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/${fitFileName(run)}');
  await file.writeAsBytes(runFit(run), flush: true);
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path, mimeType: 'application/octet-stream')], subject: 'Soleus'),
  );
}
