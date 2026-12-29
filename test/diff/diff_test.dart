import 'package:flutter_atlas/flutter_atlas.dart';
import 'package:flutter_atlas/src/diff/baseline.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../scan/fixture.dart';

Finding _finding(String rule, String title, List<Evidence> evidence) => Finding(
  rule: rule,
  severity: Severity.risk,
  title: title,
  detail: title,
  evidence: evidence,
);

Atlas _atlas(Map<String, Object?> map) => Atlas(
  meta: AtlasMeta(
    name: 'a',
    package: 'a',
    generatedAt: DateTime.utc(2026),
    toolVersion: '0',
  ),
  map: map,
  code: const {},
  findings: const [],
);

void main() {
  group('baseline', () {
    final known = _finding('empty-handler', 'A has an empty handler', const [
      Evidence('lib/a.dart', 3),
    ]);
    final baseline = Baseline.of([known]);

    test('survives moved lines and a changed title with a total', () {
      final moved = _finding('empty-handler', '1 handler in a.dart', const [
        Evidence('lib/a.dart', 90),
      ]);
      expect(baseline.newFindings([moved]), isEmpty);
    });

    test('reports another place in the same file and another file', () {
      final more = _finding('empty-handler', '2 handlers', const [
        Evidence('lib/a.dart', 3),
        Evidence('lib/a.dart', 9),
      ]);
      final elsewhere = _finding('empty-handler', 'B', const [
        Evidence('lib/b.dart', 3),
      ]);
      expect(baseline.newFindings([more]), [more]);
      expect(baseline.newFindings([known, elsewhere]), [elsewhere]);
    });

    test('is read back from disk', () {
      final fixture = Fixture();
      addTearDown(fixture.dispose);
      final path = p.join(fixture.root, 'base.json');
      baseline.save(path);
      expect(Baseline.load(path).counts, baseline.counts);
      expect(
        () => Baseline.load(p.join(fixture.root, 'missing.json')),
        throwsA(isA<AtlasException>()),
      );
    });
  });

  group('diff', () {
    Map<String, Object?> screen(String id, int line) => {
      'id': id,
      'kind': 'screen',
      'route': '/$id',
      'f': 'lib/$id.dart',
      'l': line,
    };

    test('ignores line numbers', () {
      final before = _atlas({
        'screens': [screen('a', 1)],
      });
      final after = _atlas({
        'screens': [screen('a', 50)],
      });
      expect(diffAtlases(before, after), isEmpty);
    });

    test('lists added, removed and changed items', () {
      final before = _atlas({
        'screens': [screen('a', 1)],
        'pk': [
          {'n': 'dio', 'v': '1.0.0'},
        ],
      });
      final after = _atlas({
        'screens': [screen('b', 1)],
        'pk': [
          {'n': 'dio', 'v': '2.0.0'},
        ],
        'plat': {
          'android': {
            'perm': ['CAMERA'],
          },
        },
      });
      final text = formatDiff(diffAtlases(before, after));
      expect(text, contains('+ b'));
      expect(text, contains('- a'));
      expect(text, contains('~ dio'));
      expect(text, contains('+ android permission CAMERA'));
      expect(
        formatDiff(diffAtlases(before, after), markdown: true),
        contains('- added: `b`'),
      );
    });
  });
}
