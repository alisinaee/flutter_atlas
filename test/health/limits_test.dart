import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/diff/finding_id.dart';
import 'package:flutter_atlas/src/health/code_rules.dart';
import 'package:flutter_atlas/src/health/denied_import_rule.dart';
import 'package:flutter_atlas/src/health/health.dart';
import 'package:flutter_atlas/src/health/import_selector.dart';
import 'package:flutter_atlas/src/health/resource_rules.dart';
import 'package:test/test.dart';

import 'fixture.dart';

RuleContext _layers(RuleLimits limits) {
  final base = project(
    files: {
      'pubspec.yaml': 'name: shop\n',
      'lib/domain/order.dart':
          "import 'dart:io';\n"
          "import '../data/api.dart';\n"
          "export 'package:shop/data/dto.dart';\n",
      'lib/data/api.dart': '',
      'lib/data/dto.dart': '',
    },
    code: {
      'files': [
        {'f': 'lib/domain/order.dart', 'a': 'orders', 'y': 'domain'},
        {'f': 'lib/data/api.dart', 'a': 'network', 'y': 'data'},
        {'f': 'lib/data/dto.dart', 'a': 'network', 'y': 'data'},
      ],
    },
  );
  return RuleContext(
    ir: base.ir,
    map: base.map,
    code: base.code,
    projectRoot: base.projectRoot,
    limits: limits,
  );
}

List<Finding> _denied(List<DenyImport> entries) =>
    check(const DeniedImportRule(), _layers(RuleLimits(denyImports: entries)));

RuleContext _with(
  RuleLimits limits, {
  Map<String, Object?> map = const {},
  Map<String, Object?> code = const {},
}) => RuleContext(
  ir: const [],
  map: map,
  code: code,
  projectRoot: '',
  limits: limits,
);

void main() {
  test('one finding per entry and file, at the directive lines', () {
    final finding = _denied(const [
      DenyImport(from: 'domain', to: 'data', reason: 'Keep it pure.'),
    ]).single;
    expect(finding.severity, Severity.bug);
    expect(places(finding), [
      'lib/domain/order.dart:2',
      'lib/domain/order.dart:3',
    ]);
    expect(finding.detail, contains('Keep it pure.'));
    expect(findingIds(finding), {
      'denied-import|lib/domain/order.dart|domain must not import data': 2,
    });
  });

  test('areas, patterns and a lower severity', () {
    final findings = _denied(const [
      DenyImport(
        from: 'area:orders',
        to: 'lib/**/dto.dart',
        severity: Severity.note,
      ),
      DenyImport(from: 'lib/data/**', to: 'domain'),
    ]);
    expect(places(findings.single), ['lib/domain/order.dart:3']);
    expect(findings.single.severity, Severity.note);
  });

  test('unknown layers and areas are warnings; package: names too, so far', () {
    final warnings = denyImportWarnings(
      const [
        DenyImport(from: 'domian', to: 'area:nowhere'),
        DenyImport(from: 'domain', to: 'area:orders'),
        DenyImport(from: 'lib/**', to: 'package:flutter'),
      ],
      {'orders'},
    );
    expect(warnings, hasLength(3));
    expect(warnings[0], startsWith('deny_imports[0].from: "domian"'));
    expect(warnings[1], contains('no area "nowhere"'));
    expect(warnings[2], startsWith('deny_imports[2].to:'));
  });

  test('more loops than max_import_cycles is a bug', () {
    Finding loop(int? limit) => check(
      const ImportLoopRule(),
      _with(
        RuleLimits(maxImportCycles: limit),
        code: {
          'fc': [3, 2],
        },
      ),
    ).single;
    expect(loop(null).severity, Severity.note);
    expect(loop(2).severity, Severity.note);
    expect(loop(2).detail, loop(null).detail);
    expect(loop(1).severity, Severity.bug);
    expect(loop(1).detail, contains('over max_import_cycles: 1'));
    expect(findingIds(loop(0)), findingIds(loop(null)));
  });

  test('min_translation_coverage replaces the 90%', () {
    List<Finding> run(num? limit) => check(
      const TranslationsIncompleteRule(),
      _with(
        RuleLimits(minTranslationCoverage: limit),
        map: {
          'i18n': {
            'total': 1000,
            'langs': [
              {'c': 'de', 'n': 949},
            ],
          },
        },
      ),
    );
    expect(run(null), isEmpty);
    expect(run(90), isEmpty);
    final finding = run(95).single;
    expect(finding.severity, Severity.bug);
    expect(finding.title, '1 language has under 95% of translations');
    expect(finding.detail, contains('de at 94%'));
  });
}
