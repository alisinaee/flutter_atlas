import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/project/project_layer.dart';
import 'package:flutter_atlas/src/report/assets.g.dart';
import 'package:flutter_atlas/src/report/html_report.dart';
import 'package:test/test.dart';

final Atlas _atlas = Atlas(
  meta: AtlasMeta(
    name: 'Sample',
    package: 'sample',
    generatedAt: DateTime.utc(2026, 12, 30),
    toolVersion: '0.1.0',
  ),
  map: const {'screens': <Object?>[], 'api': <Object?>[]},
  code: const {'files': <Object?>[]},
  findings: const [
    Finding(
      rule: 'atlas-rule',
      severity: Severity.bug,
      title: 'From the atlas',
      detail: 'detail',
      evidence: [Evidence('lib/main.dart', 1)],
    ),
  ],
);

ProjectView _view({bool isEmpty = false}) => ProjectView(
  map: const {'screens': <Object?>[], 'api': <Object?>[], 'merged': true},
  findings: const [],
  suppressed: const [],
  views: const [
    {
      'id': 'payments',
      'title': '</script>',
      'group': 'G',
      'blocks': <Object?>[],
    },
  ],
  coverage: const {
    'routes': CategoryCoverage(total: 50, resolved: 41, byOverride: 6),
  },
  problems: const [],
  stale: const [],
  status: const ProjectStatus(),
  isEmpty: isEmpty,
);

Map<String, Object?> _payload(String html) {
  final json = RegExp(
    r'<script id="atlas-data" type="application/json">(.*?)</script>',
    dotAll: true,
  ).firstMatch(html)![1]!;
  return jsonDecode(json) as Map<String, Object?>;
}

void main() {
  group('project layer in the page', () {
    test('a non-empty view replaces map and findings and adds `project`', () {
      final payload = _payload(renderHtml(_atlas, project: _view()));

      expect((payload['map']! as Map)['merged'], isTrue);
      expect(payload['findings'], isEmpty);
      final project = payload['project']! as Map<String, Object?>;
      expect(((project['views']! as List).single as Map)['title'], '</script>');
      expect((project['coverage']! as Map)['routes'], {
        'total': 50,
        'resolved': 41,
        'byOverride': 6,
      });
    });

    test('an empty layer, panel and notes leave the page unchanged', () {
      final before = renderHtml(_atlas);
      final after = renderHtml(
        _atlas,
        project: _view(isEmpty: true),
        panel: const {'landing': null, 'hiddenTabs': <String>[], 'order': []},
      );

      expect(after, before);
      expect(
        _payload(after).keys,
        isNot(anyOf(contains('project'), contains('panel'), contains('notes'))),
      );
    });

    test('passes panel settings and notes through', () {
      const panel = {
        'landing': 'custom:payments',
        'hiddenTabs': ['packages'],
        'order': <String>[],
      };
      const notes = [
        {'id': 'n1', 'text': '<b>', 'targetKind': 'screen'},
      ];
      final payload = _payload(renderHtml(_atlas, panel: panel, notes: notes));

      expect(payload['panel'], panel);
      expect(payload['notes'], notes);
    });
  });

  group('custom view script', () {
    final source = File('web/js/09-custom-views.js').readAsStringSync();

    test('is embedded before the router', () {
      final at = reportJs.indexOf('function flowGraphBlock');

      expect(at, greaterThan(0));
      expect(at, lessThan(reportJs.indexOf('const VIEWS = {')));
    });

    test('never turns project text into markup', () {
      for (final sink in [
        'innerHTML',
        'outerHTML',
        'insertAdjacentHTML',
        'document.write',
        'DOMParser',
        'createContextualFragment',
        'eval(',
        'new Function',
      ]) {
        expect(source.contains(sink), isFalse, reason: sink);
      }
    });

    test(
      'coerces markdown text, sanitizes verb classes, and pins panel order',
      () {
        expect(source, contains('const src = String(text);'));
        expect(source, contains('src.slice(last, match.index)'));
        expect(source, contains(r"/^[A-Z0-9_-]+$/i.test(verb)"));
        expect(
          source,
          contains(
            "return pinned.length ? [['', pinned]].concat(rest) : rest;",
          ),
        );
        expect(
          source,
          contains(
            "if (!node.screen) return el('div', props, text, ev ? evidenceLink(ev) : null);",
          ),
        );
      },
    );
  });
}
