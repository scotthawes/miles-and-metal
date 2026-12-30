import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class MediaStore {
  MediaStore._();

  static String? _dir;

  static Future<void> init() async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory('${docs.path}/exercise_media');
      if (!await dir.exists()) await dir.create(recursive: true);
      _dir = dir.path;
    } catch (_) {
      _dir = null;
    }
  }

  static bool get ready => _dir != null;

  @visibleForTesting
  static set directory(String? path) => _dir = path;

  static String? pathFor(String basename) =>
      (_dir == null || basename.isEmpty || basename.contains('/') || basename.contains(r'\'))
          ? null
          : '$_dir/$basename';

  static Future<String?> importFor(String exerciseId, String srcPath) async {
    if (_dir == null) return null;
    try {
      final base = _newName(exerciseId, extOf(srcPath));
      await File(srcPath).copy('$_dir/$base');
      return base;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> saveBytes(String exerciseId, String ext, Uint8List bytes) async {
    if (_dir == null) return null;
    try {
      final base = _newName(exerciseId, ext);
      await File('$_dir/$base').writeAsBytes(bytes, flush: true);
      return base;
    } catch (_) {
      return null;
    }
  }

  static Future<Uint8List?> readBytes(String basename) async {
    final p = pathFor(basename);
    if (p == null) return null;
    try {
      final f = File(p);
      return await f.exists() ? await f.readAsBytes() : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> delete(String basename) async {
    final path = pathFor(basename);
    if (path == null) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  static Set<String> names() {
    if (_dir == null) return {};
    try {
      return {
        for (final f in Directory(_dir!).listSync())
          if (f is File) f.uri.pathSegments.last,
      };
    } catch (_) {
      return {};
    }
  }

  static Future<void> clearAll() async {
    if (_dir == null) return;
    try {
      for (final f in Directory(_dir!).listSync()) {
        if (f is File) await f.delete();
      }
    } catch (_) {}
  }

  static int _seq = 0;

  // The exercise id and extension are interpolated into a filename, and on
  // the backup-restore path the id comes from the backup file itself — a
  // crafted `../../x` must never escape the media directory. Anything that
  // is not a plain filename character becomes '_'.
  static String _newName(String exerciseId, String ext) {
    final safeId = exerciseId.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final safeExt = ext.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return '$safeId-${DateTime.now().microsecondsSinceEpoch}-${_seq++}.${safeExt.isEmpty ? 'dat' : safeExt}';
  }

  static String extOf(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) return 'dat';
    return path.substring(dot + 1).toLowerCase();
  }

  static const videoExtensions = {'mp4', 'mov', 'm4v', 'webm', 'mkv', '3gp', 'avi'};

  static bool isVideo(String basename) => videoExtensions.contains(extOf(basename));
}
