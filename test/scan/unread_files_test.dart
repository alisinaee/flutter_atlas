import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/mcp/atlas_index.dart';
import 'package:flutter_atlas/src/scan/parsed_sources.dart';
import 'package:flutter_atlas/src/scan/scan_service.dart';
import 'package:test/test.dart';

import 'fixture.dart';

const String _unresolvedNavigation = '''
import 'package:flutter/material.dart';

class Go extends StatelessWidget {
  const Go({super.key, required this.next});
  final String next;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => Navigator.pushNamed(context, next),
    child: const Text('Go'),
  );
}
''';

void main() {
  late Fixture fixture;

  setUp(() => fixture = Fixture.app());
  tearDown(() => fixture.dispose());

  AtlasIndex scan() => AtlasIndex(
    // Through JSON, as a saved map is read.
    atlas: Atlas.fromJson(scanProjectSync(fixture.root).toJson()),
    projectRoot: fixture.root,
  );

  test('files that were not read in full are gaps with a line', () {
    fixture.write('lib/broken.dart', 'class A {}\nclass { ((\n');
    File(fixture.path('lib/binary.dart')).writeAsBytesSync([0xff, 0xfe]);

    final index = scan();
    final gaps = [
      for (final gap in index.gaps(isUnresolvedUrl: (_) => false))
        if (gap['gap'] == 'file') '${gap['file']}:${gap['line']}',
    ];
    expect(gaps, ['lib/binary.dart:1', 'lib/broken.dart:2']);
    expect(index.listGaps()['totalUnreadFiles'], 2);
    expect('${index.atlas.toJson()}', isNot(contains('path = ')));
  });

  test('excluded files are not reported, and clean projects have none', () {
    expect(scan().atlas.meta.toJson(), isNot(contains('unreadFiles')));
    fixture.write('lib/broken.dart', 'class { ((\n');
    fixture.write('flutter_atlas.yaml', "exclude: ['lib/broken.dart']\n");
    expect(scan().atlas.meta.unreadFiles, isEmpty);
  });

  test('a file added after the scan makes the map stale', () {
    final index = scan();
    expect(index.overview()['stale'], isFalse);
    expect(index.listItems(kind: 'screens')['stale'], isFalse);

    fixture.write('lib/l10n/generated.dart', 'class L {}\n');
    expect(index.overview()['stale'], isFalse);

    fixture.write('lib/added.dart', 'class Added {}\n');
    expect(index.overview()['stale'], isTrue);
    expect(index.listItems(kind: 'screens')['stale'], isTrue);
    // The quoted lines themselves are still right.
    expect(index.getEvidence(file: 'lib/main.dart', line: 1)['stale'], isFalse);
  });

  test('list_gaps stays in its size limit and says when it is cut', () {
    // Not written to disk: Windows refuses paths this long.
    final json = scanProjectSync(fixture.root).toJson();
    (json['meta']! as Map<String, Object?>)['unreadFiles'] = [
      for (var i = 0; i < 30; i++)
        UnreadFile(
          'lib/${'long_folder_name/' * 30}broken_$i.dart',
          1,
          'Syntax error: ${'long reason ' * 40}',
        ).toJson(),
    ];
    final gaps = AtlasIndex(
      atlas: Atlas.fromJson(json),
      projectRoot: fixture.root,
    ).listGaps();
    expect(gaps['totalUnreadFiles'], 30);
    expect(gaps['truncated'], isTrue);
    expect(jsonEncode(gaps).length, lessThanOrEqualTo(maxResponseChars));
  });

  test('an edited unread file makes the gaps stale beside other gaps', () {
    fixture
      ..write('lib/broken.dart', 'class { ((\n')
      ..write('lib/go.dart', _unresolvedNavigation);
    final index = scan();
    expect(index.listGaps()['totalUnresolved'], greaterThan(0));
    expect(index.listGaps()['stale'], isFalse);
    fixture.write('lib/broken.dart', 'class Fixed {}\n');
    expect(index.listGaps()['stale'], isTrue);
  });

  test('asking for a file added after the scan says the map is stale', () {
    final index = scan();
    fixture.write('lib/added.dart', 'class Added {}\n');
    expect(index.findByFile(file: 'lib/added.dart')['stale'], isTrue);
  });

  test('only the l10n folder is left out, not names that start like it', () {
    expect(isScannedSource('lib/l10n/app_en.dart'), isFalse);
    expect(isScannedSource('lib/l10n_helper.dart'), isTrue);
  });
}
