import 'dart:io';

import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/mcp/atlas_index.dart';
import 'package:test/test.dart';

AtlasIndex _index({
  Map<String, Object?> map = const {},
  Map<String, Object?> code = const {},
}) {
  final root = Directory.systemTemp.createTempSync('flutter_atlas_index_');
  addTearDown(() => root.deleteSync(recursive: true));
  return AtlasIndex(
    projectRoot: root.path,
    atlas: Atlas(
      meta: AtlasMeta(
        name: 'Demo',
        package: 'demo',
        generatedAt: DateTime.utc(2027),
        toolVersion: '0.0.0',
        dirty: false,
        fileHashes: const {},
      ),
      map: map,
      code: code,
      findings: const [],
    ),
  );
}

void main() {
  test('a Riverpod holder is traced through the name of its provider', () {
    final index = _index(
      map: {
        'screens': [
          {
            'id': 'CartScreen',
            'f': 'lib/cart.dart',
            'l': 3,
            'logic': ['cartProvider'],
          },
        ],
        'logic': [
          {
            'n': 'CartNotifier',
            'f': 'lib/c.dart',
            'l': 1,
            'prov': 'cartProvider',
          },
        ],
      },
    );
    for (final name in ['CartNotifier', 'cartProvider']) {
      final links = index.traceLinks(target: name)['links']! as List;
      expect(links.single, containsPair('screen', 'CartScreen'), reason: name);
    }
  });

  test('a link in a shared helper says where it is called from', () {
    final index = _index(
      map: {
        'edges': [
          {
            'a': 'Home',
            'b': 'Detail',
            'f': 'lib/open.dart',
            'l': 4,
            'by': [
              for (var i = 1; i <= 9; i++)
                {'c': 'Home', 'f': 'lib/home.dart', 'l': i},
            ],
          },
        ],
      },
    );
    final edge = (index.navigationGraph()['edges']! as List).single as Map;
    expect(edge['calledFrom'], hasLength(8));
    expect(edge['calledFromCount'], 9);
    expect((edge['calledFrom'] as List).first, {
      'widget': 'Home',
      'file': 'lib/home.dart',
      'line': 1,
    });
  });

  test('the overview names every language but details only the worst', () {
    final index = _index(
      map: {
        'i18n': {
          'total': 10,
          'langs': [
            {'c': 'en', 'n': 10},
            for (var i = 0; i < 8; i++) {'c': 'l$i', 'n': i},
          ],
        },
      },
    );
    final i18n = index.overview()['i18n']! as Map;
    expect(i18n['languages'], hasLength(9));
    expect(i18n['incompleteCount'], 8);
    expect(i18n['mostIncomplete'], hasLength(5));
    expect((i18n['mostIncomplete'] as List).first, {
      'language': 'l0',
      'translated': 0,
    });
  });

  test('a file names the nearest screens it affects and counts the rest', () {
    const screens = 20;
    final index = _index(
      code: {
        'files': [
          {'f': 'lib/base.dart'},
          for (var i = 0; i < screens; i++)
            {'f': 'lib/s$i.dart', 's': 'Screen$i'},
        ],
        // Each file is imported by the next one only.
        'imp': [
          for (var i = 0; i < screens; i++) [i + 1, i],
        ],
      },
    );
    final impact = index.impactOfFile(file: 'lib/base.dart');
    final affected = impact['affectedScreens']! as List;
    expect(affected, hasLength(15));
    expect(affected.first, 'Screen0');
    expect(impact['affectedScreensCount'], screens);
  });

  test('a request leads back to the button and screens that start it', () {
    final index = _index(
      map: {
        'screens': [
          {
            'id': 'UserScreen',
            'f': 'lib/user.dart',
            'l': 3,
            'parts': ['BlockButton'],
          },
        ],
        'api': [
          {
            'v': 'POST',
            'u': '/api/block/{id}',
            'f': 'lib/repository.dart',
            'l': 9,
            'by': [
              {
                'f': 'lib/user.dart',
                'l': 20,
                'c': 'BlockButton',
                'on': 'TextButton.onPressed',
                'txt': 'Block',
              },
            ],
          },
        ],
      },
    );
    // The whole address, and the part a person remembers.
    for (final target in ['POST /api/block/{id}', '/api/block']) {
      final result = index.traceLinks(target: target, direction: 'backward');
      final link = (result['links']! as List).single as Map;
      expect(link, containsPair('startedIn', 'BlockButton'), reason: target);
      expect(link, containsPair('label', 'Block'));
      expect(link, containsPair('line', 20));
      expect(link, containsPair('screens', ['UserScreen']));
    }
  });
}
