import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/services/media_store.dart';

void main() {
  late Directory root;
  late Directory mediaDir;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('media_store_test');
    mediaDir = Directory('${root.path}/exercise_media')..createSync(recursive: true);
    MediaStore.directory = mediaDir.path;
  });

  tearDown(() async {
    MediaStore.directory = null;
    if (root.existsSync()) await root.delete(recursive: true);
  });

  test('a traversal exercise id cannot escape the media directory', () async {
    final saved = await MediaStore.saveBytes('../../pwned', 'jpg', Uint8List.fromList([1, 2, 3]));

    expect(saved, isNotNull);
    expect(saved, isNot(contains('/')));
    expect(saved!.split('/'), hasLength(1));
    expect(File('${mediaDir.path}/$saved').existsSync(), isTrue);
    expect(File('${root.path}/pwned').existsSync(), isFalse);
    expect(
      root
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => !f.path.startsWith(mediaDir.path)),
      isEmpty,
      reason: 'nothing is written outside the media directory',
    );
  });

  test('a traversal extension cannot escape either', () async {
    final saved = await MediaStore.saveBytes('ex1', '../../evil', Uint8List.fromList([1]));

    expect(saved, isNotNull);
    expect(File('${mediaDir.path}/$saved').existsSync(), isTrue);
    expect(
      root
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => !f.path.startsWith(mediaDir.path)),
      isEmpty,
    );
  });

  test('pathFor and delete refuse names with separators', () async {
    await MediaStore.saveBytes('ex1', 'jpg', Uint8List.fromList([1]));
    final outside = File('${root.path}/keep.txt')..writeAsStringSync('keep');

    expect(MediaStore.pathFor('../keep.txt'), isNull);
    await MediaStore.delete('../keep.txt');
    expect(outside.existsSync(), isTrue);
  });
}
