import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../model/run_session.dart';
import 'gpx.dart';

Future<void> shareRunGpx(RunSession run) async {
  final dir = await getTemporaryDirectory();
  final name = run.name.trim().isEmpty ? run.id : run.name.trim();
  final file = File('${dir.path}/gymmane-$name.gpx');
  await file.writeAsString(runGpx(run), flush: true);
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path, mimeType: 'application/gpx+xml')], subject: 'GymMane'),
  );
}
