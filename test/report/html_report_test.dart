import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/report/html_report.dart';
import 'package:test/test.dart';

Atlas _makeAtlas({
  String name = 'Sample App',
  String? repositoryUrl = 'https://github.com/example/sample_app',
  String? commit = '0123456789abcdef0123456789abcdef01234567',
  bool dirty = false,
  Map<String, Object?>? map,
  Map<String, Object?>? code,
  List<Finding>? findings,
}) {
  return Atlas(
    meta: AtlasMeta(
      name: name,
      package: 'sample_app',
      generatedAt: DateTime.utc(2026, 12, 29, 10, 0),
      toolVersion: '0.1.0-dev.1',
      commit: commit,
      dirty: dirty,
      repositoryUrl: repositoryUrl,
      fileHashes: const {'lib/main.dart': 'abc123'},
    ),
    map:
        map ??
        const {
          'nfiles': 1,
          'lines': 10,
          'nwidget': 1,
          'ntest': 0,
          'screens': [],
          'edges': [],
          'logic': [],
          'api': [],
          'store': [],
          'hard': [],
          'pk': [],
          'cov': {
            'files': [1, 1],
            'routes': [0, 0],
            'api': [0, 0],
            'trig': [0, 0],
            'callbacks': 0,
          },
        },
    code:
        code ??
        const {
          'files': [
            {
              'f': 'lib/main.dart',
              'a': 'app',
              'y': 'interface',
              'n': 10,
              'x': 1,
              'ch': 1,
            },
          ],
          'imp': [],
          'ae': [],
          'le': [],
          'fc': [],
          'fcx': [],
          'ac': [],
          'viol': [],
          'nviol': 0,
          'commits': 1,
          'cls': [],
          'sys': [],
        },
    findings: findings ?? const [],
  );
}

Map<String, Object?> _extractEmbeddedPayload(String html) {
  final match = RegExp(
    r'<script id="atlas-data" type="application/json">(.*?)</script>',
    dotAll: true,
  ).firstMatch(html);
  expect(match, isNotNull, reason: 'Embedded JSON script tag is missing.');
  return jsonDecode(match!.group(1)!) as Map<String, Object?>;
}

void main() {
  group('renderHtml', () {
    test('escapes </script>, <, U+2028, and U+2029 in embedded JSON', () {
      const hostile =
          'Hello </script><script>alert(1)</script> \u2028 line \u2029 sep';
      final atlas = _makeAtlas(
        name: 'Bad <Title> & "Quotes"',
        findings: const [
          Finding(
            rule: 'xss-check',
            severity: Severity.bug,
            title: hostile,
            detail: 'Also /*__ATLAS_JS__*/ and __ATLAS_TITLE__',
            evidence: [Evidence('lib/main.dart', 1)],
            fix: 'Escape output </script>',
          ),
        ],
      );

      final html = renderHtml(atlas);

      expect(
        html,
        contains('<title>Bad &lt;Title&gt; &amp; &quot;Quotes&quot;'),
      );
      final scriptMatch = RegExp(
        r'<script id="atlas-data" type="application/json">(.*?)</script>',
        dotAll: true,
      ).firstMatch(html);
      expect(scriptMatch, isNotNull);
      final rawJson = scriptMatch!.group(1)!;
      expect(rawJson, isNot(contains('</script>')));
      expect(rawJson, isNot(contains('<')));
      expect(rawJson, isNot(contains('\u2028')));
      expect(rawJson, isNot(contains('\u2029')));
      expect(rawJson, contains(r'\u003c/script>'));
      expect(rawJson, contains(r'\u2028'));
      expect(rawJson, contains(r'\u2029'));

      final payload = jsonDecode(rawJson) as Map<String, Object?>;
      final finding =
          (payload['findings']! as List<Object?>).single
              as Map<String, Object?>;
      expect(finding['title'], hostile);
      expect(finding['detail'], 'Also /*__ATLAS_JS__*/ and __ATLAS_TITLE__');
    });

    test('includes strict CSP and no http(s) subresources', () {
      final html = renderHtml(_makeAtlas());

      expect(
        html,
        contains(
          '<meta http-equiv="Content-Security-Policy" '
          'content="default-src \'none\'; style-src \'unsafe-inline\'; '
          'script-src \'unsafe-inline\'; img-src data:;">',
        ),
      );
      expect(RegExp(r'<link\b', caseSensitive: false).hasMatch(html), isFalse);
      expect(
        RegExp(r'<script\b[^>]*\bsrc\s*=', caseSensitive: false).hasMatch(html),
        isFalse,
      );
      expect(
        RegExp(
          r'<img\b[^>]*\bsrc\s*=\s*["\x27]?https?:',
          caseSensitive: false,
        ).hasMatch(html),
        isFalse,
      );
      expect(
        RegExp(r'url\(\s*["\x27]?https?:', caseSensitive: false).hasMatch(html),
        isFalse,
      );
      expect(html, isNot(contains('fonts.googleapis.com')));
      expect(html, isNot(contains('Overpass')));
    });

    test('rejects unsafe repository URLs and keeps valid https URLs', () {
      const unsafeUrls = [
        'javascript:alert(1)',
        'http://github.com/example/app',
        'data:text/html,<script>alert(1)</script>',
        'file:///etc/passwd',
        'https://user:pass@github.com/example/app',
        'not a url',
        '',
      ];

      for (final unsafe in unsafeUrls) {
        expect(sanitizeRepositoryUrl(unsafe), isNull, reason: unsafe);
        final payload = _extractEmbeddedPayload(
          renderHtml(_makeAtlas(repositoryUrl: unsafe)),
        );
        final meta = payload['meta']! as Map<String, Object?>;
        expect(meta.containsKey('repositoryUrl'), isFalse, reason: unsafe);
      }

      expect(
        sanitizeRepositoryUrl('https://github.com/example/app.git/'),
        'https://github.com/example/app',
      );
      final validPayload = _extractEmbeddedPayload(
        renderHtml(
          _makeAtlas(repositoryUrl: 'https://github.com/example/app.git'),
        ),
      );
      final validMeta = validPayload['meta']! as Map<String, Object?>;
      expect(validMeta['repositoryUrl'], 'https://github.com/example/app');
    });

    test('embeds dirty flag, commit, projectRoot, and omits fileHashes', () {
      final withoutRoot = _extractEmbeddedPayload(
        renderHtml(_makeAtlas(dirty: true)),
      );
      expect(withoutRoot.containsKey('projectRoot'), isFalse);
      final meta = withoutRoot['meta']! as Map<String, Object?>;
      expect(meta['dirty'], isTrue);
      expect(meta['commit'], '0123456789abcdef0123456789abcdef01234567');
      expect(meta.containsKey('fileHashes'), isFalse);

      final withRoot = _extractEmbeddedPayload(
        renderHtml(_makeAtlas(), projectRoot: '/Users/dev/sample_app'),
      );
      expect(withRoot['projectRoot'], '/Users/dev/sample_app');
    });

    test('contains no app-specific names or accuracy table references', () {
      final html = renderHtml(_makeAtlas());
      final template = html.replaceFirst(
        RegExp(
          r'<script id="atlas-data" type="application/json">.*?</script>',
          dotAll: true,
        ),
        '',
      );
      for (final forbidden in [
        'EShop',
        'Lichess',
        'Wonderous',
        'accuracy.json',
        'MainView',
        'app_links_service',
      ]) {
        expect(template, isNot(contains(forbidden)), reason: forbidden);
      }
    });

    test('generated assets.g.dart is up to date with web/*', () {
      final result = Process.runSync(Platform.resolvedExecutable, [
        'run',
        'tool/embed_assets.dart',
        '--check',
      ]);
      expect(
        result.exitCode,
        0,
        reason: '${result.stdout}\n${result.stderr}'.trim(),
      );
    });
  });
}
