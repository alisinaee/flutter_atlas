import 'dart:io';

import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/health/health.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// Builds a rule context over a temporary made-up project.
///
/// Every Dart file under `lib/` gets an empty IR record unless [ir] has one.
RuleContext project({
  Map<String, String> files = const {},
  List<Map<String, Object?>> ir = const [],
  Map<String, Object?> map = const {},
  Map<String, Object?> code = const {},
  String? pubCache,
}) {
  final root = Directory.systemTemp.createTempSync('atlas_health_');
  addTearDown(() => root.deleteSync(recursive: true));
  for (final entry in files.entries) {
    File(p.join(root.path, entry.key))
      ..createSync(recursive: true)
      ..writeAsStringSync(entry.value);
  }
  final described = {for (final record in ir) record['f']};
  return RuleContext(
    ir: [
      ...ir,
      for (final path in files.keys)
        if (path.startsWith('lib/') &&
            path.endsWith('.dart') &&
            !described.contains(path))
          {'f': path},
    ],
    map: map,
    code: code,
    projectRoot: root.path,
    pubCacheDir: pubCache,
  );
}

/// Runs one rule, failing the test if the rule itself threw.
List<Finding> check(Rule rule, RuleContext context) {
  final findings = runRules(context, rules: [rule]);
  expect(findings.where((f) => f.rule == 'internal-error'), isEmpty);
  return findings;
}

/// `file:line` for each evidence entry of [finding].
List<String> places(Finding finding) => [
  for (final e in finding.evidence) '${e.file}:${e.line}',
];

/// An IR record with one class holding one method made of [ops].
Map<String, Object?> irMethod(
  String file,
  List<Map<String, Object?>> ops, {
  String className = 'Page',
  String method = 'build',
}) => {
  'f': file,
  'classes': [
    {
      'n': className,
      'm': [
        {'n': method, 'l': 1, 'e': 99, 'ops': ops},
      ],
    },
  ],
};
