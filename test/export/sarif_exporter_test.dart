import 'dart:convert';

import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/cli/cli_context.dart';
import 'package:flutter_atlas/src/cli/cli_runner.dart';
import 'package:flutter_atlas/src/export/sarif_exporter.dart';
import 'package:flutter_atlas/src/health/health.dart';
import 'package:test/test.dart';

import '../scan/fixture.dart';

Finding _finding({
  String rule = 'empty-handler',
  Severity severity = Severity.risk,
  List<Evidence> evidence = const [Evidence('lib/a.dart', 3)],
}) => Finding(
  rule: rule,
  severity: severity,
  title: 'Title',
  detail: 'Detail',
  evidence: evidence,
  fix: 'Fix it.',
);

Map<String, dynamic> _run(Map<String, Object?> log) =>
    (jsonDecode(jsonEncode(log)) as Map)['runs'][0] as Map<String, dynamic>;

List<String> _fingerprints(List<Finding> findings) => [
  for (final result in _run(sarifLog(findings))['results'] as List)
    result['partialFingerprints'][sarifFingerprintKey] as String,
];

/// The properties SARIF 2.1.0 requires, and what code scanning needs.
void _checkStructure(Map<String, Object?> log) {
  final json = jsonDecode(jsonEncode(log)) as Map;
  expect(json['version'], '2.1.0');
  expect(json[r'$schema'], contains('sarif-2.1.0'));
  expect(json['runs'], hasLength(1));
  final run = json['runs'][0] as Map;
  final driver = run['tool']['driver'] as Map;
  expect(driver['name'], isNotEmpty);
  final rules = driver['rules'] as List;
  expect({for (final r in rules) r['id']}, hasLength(rules.length));
  for (final rule in rules) {
    expect(rule['shortDescription']['text'], isNotEmpty);
  }
  for (final result in run['results'] as List) {
    expect(result['message']['text'], isNotEmpty);
    expect(rules[result['ruleIndex'] as int]['id'], result['ruleId']);
    expect(result['level'], isIn(['error', 'warning', 'note']));
    final places = [
      ...result['locations'] as List,
      ...result['relatedLocations'] as List? ?? const [],
    ];
    for (final place in places) {
      final physical = place['physicalLocation'];
      final uri = physical['artifactLocation']['uri'] as String;
      expect(Uri.parse(uri).hasScheme, isFalse);
      expect(uri, isNot(startsWith('/')));
      expect(uri, isNot(contains(r'\')));
      expect(physical['region']['startLine'], greaterThan(0));
    }
  }
}

void main() {
  test('has every built-in rule, and unknown ones', () {
    final log = sarifLog([_finding(rule: 'internal-error')]);
    _checkStructure(log);
    final rules = _run(log)['tool']['driver']['rules'] as List;
    expect(rules, hasLength(defaultRules.length + 1));
    expect(rules.first['shortDescription']['text'], defaultRules.first.summary);
  });

  test('maps severities to levels', () {
    final log = sarifLog([
      for (final severity in Severity.values) _finding(severity: severity),
    ]);
    expect((_run(log)['results'] as List).map((r) => r['level']), [
      'error',
      'warning',
      'note',
    ]);
  });

  test('puts all evidence in, with encoded repository paths', () {
    final log = sarifLog([
      _finding(
        evidence: const [
          Evidence('lib/a b#1.dart', 3),
          Evidence('lib/c.dart', 9),
        ],
      ),
    ], pathPrefix: 'apps/my app');
    _checkStructure(log);
    final result = (_run(log)['results'] as List).single;
    expect(
      result['locations'][0]['physicalLocation']['artifactLocation']['uri'],
      'apps/my%20app/lib/a%20b%231.dart',
    );
    final related = result['relatedLocations'] as List;
    expect(related.single['id'], 1);
    expect(related.single['physicalLocation']['region']['startLine'], 9);
  });

  test('fingerprints ignore lines and tell twins apart', () {
    final before = _fingerprints([_finding()]);
    final moved = _fingerprints([
      _finding(evidence: const [Evidence('lib/a.dart', 40)]),
    ]);
    expect(moved, before);
    final other = _fingerprints([
      _finding(evidence: const [Evidence('lib/b.dart', 3)]),
    ]);
    expect(other, isNot(before));
    expect(_fingerprints([_finding(), _finding()]).toSet(), hasLength(2));
  });

  test('check --format sarif keeps fresh findings and the exit code', () async {
    final fixture = Fixture.app();
    addTearDown(fixture.dispose);
    final out = StringBuffer();
    final context = CliContext(out: out, err: StringBuffer());
    Future<(int, List<dynamic>)> check(List<String> more) async {
      out.clear();
      final code = await runCli([
        'check',
        fixture.root,
        '--format',
        'sarif',
        ...more,
      ], context: context);
      final log = jsonDecode('$out') as Map<String, Object?>;
      _checkStructure(log);
      return (code, _run(log)['results'] as List);
    }

    // Below --fail-on bug: reported, but the check passes.
    final (code, all) = await check(const []);
    expect(code, 0);
    expect(all.map((r) => r['ruleId']), contains('empty-handler'));
    expect((await check(['--fail-on', 'risk'])).$1, 1);

    await runCli(['check', fixture.root, '--write-baseline'], context: context);
    final baseline = fixture.path('flutter_atlas_baseline.json');
    final (after, fresh) = await check(['--baseline', baseline]);
    expect(after, 0);
    expect(fresh, isEmpty);
  });
}
