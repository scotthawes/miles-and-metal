import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/services/sqlite_reader.dart';

/// A minimal real SQLite database (page size 512, table t with rows
/// (1, 'alpha', 1.5), (2, 'beta', 2.5), (3, 'gamma', 3.5)), generated with
/// Python's sqlite3 module. Truncations of it are the adversarial inputs:
/// a FitNotes export interrupted mid-write must never crash the import.
const _fixtureB64 = 'U1FMaXRlIGZvcm1hdCAzAAIAAQEAQCAgAAAAAgAAAAIAAAAAAAAAAAAAAAEAAAAEAAAAAAAAAAAAAAABAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAACAC56cQ0AAAABAbQAAbQAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAEoBBxcPDwGBA3RhYmxldHQCQ1JFQVRFIFRBQkxFIHQoaWQgSU5URUdFUiBQUklNQVJZIEtFWSwgbmFtZSBURVhULCB2YWwgUkVBTCkNAAAAAwHIAAHtAdsByAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAARAwQAFwdnYW1tYUAMAAAAAAAAEAIEABUHYmV0YUAEAAAAAAAAEQEEABcHYWxwaGE/+AAAAAAAAA==';

void main() {
  final bytes = base64Decode(_fixtureB64);

  test('the intact fixture reads every row', () {
    final db = SqliteDb.open(bytes)!;
    final rows = db.rows('t');
    expect(rows.map((r) => r['name']), ['alpha', 'beta', 'gamma']);
    expect(rows.map((r) => r['id']), [1, 2, 3]);
  });

  test('no truncation length throws, in open() or rows()', () {
    for (var len = 0; len <= bytes.length; len++) {
      final slice = bytes.sublist(0, len);
      final db = SqliteDb.open(slice);
      if (db != null) db.rows('t');
    }
  });

  test('a file truncated mid-page yields the rows that are fully present', () {
    // Cell payloads sit at offsets 968/987/1005 (rows gamma/beta/alpha);
    // cutting at 1010 leaves gamma and beta complete, alpha partial.
    final db = SqliteDb.open(bytes.sublist(0, 1010))!;
    final names = [for (final r in db.rows('t')) r['name']];
    expect(names, containsAll(['beta', 'gamma']));
    expect(names, isNot(contains('alpha')));
  });

  test('a corrupt cell count does not throw and intact rows survive', () {
    final corrupt = Uint8List.fromList(bytes);
    corrupt[515] = 0xFF; // page-2 cell count := 65535
    corrupt[516] = 0xFF;
    final db = SqliteDb.open(corrupt)!;
    expect(db.rows('t').map((r) => r['name']), containsAll(['alpha', 'beta', 'gamma']));
  });

  test('a bogus cell pointer is skipped, the other rows survive', () {
    final corrupt = Uint8List.fromList(bytes);
    corrupt[520] = 0xFF; // first cell pointer := near page end, outside file
    corrupt[521] = 0xFF;
    final db = SqliteDb.open(corrupt)!;
    final names = [for (final r in db.rows('t')) r['name']];
    expect(names, containsAll(['beta', 'gamma']));
    expect(names, isNot(contains('alpha')));
  });

  test('a file truncated inside the cell-pointer array keeps complete rows', () {
    // Only the first cell pointer survives (row alpha, whose payload is past
    // the cut): no rows, but also no exception.
    final db = SqliteDb.open(bytes.sublist(0, 522))!;
    expect(db.rows('t'), isEmpty);
  });
}
