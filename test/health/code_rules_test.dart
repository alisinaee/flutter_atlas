import 'dart:io';

import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/health/code_rules.dart';
import 'package:flutter_atlas/src/health/health.dart';
import 'package:test/test.dart';

import 'fixture.dart';

Map<String, Object?> _hot({int changes = 9, bool tested = false}) => {
  'files': [
    {'f': 'lib/big.dart', 'ch': changes, 'x': 70, 't': tested},
  ],
};

class _BrokenRule extends Rule {
  @override
  String get id => 'broken';

  @override
  String get summary => 'Always throws.';

  @override
  Iterable<Finding> run(RuleContext context) => throw StateError('boom');
}

void main() {
  group('import-loop', () {
    List<Finding> run(List<int> sizes) => check(
      const ImportLoopRule(),
      project(
        files: {
          'lib/a.dart': "// a\nimport 'b.dart';",
          'lib/b.dart': "// b\nimport 'a.dart';",
        },
        code: {
          'fc': sizes,
          'fcx': [
            if (sizes.isNotEmpty) ['lib/a.dart', 'lib/b.dart'],
          ],
        },
      ),
    );

    test('notes a loop of up to 20 files and cites the imports', () {
      final finding = run([20]).single;
      expect(finding.severity, Severity.note);
      expect(places(finding), ['lib/a.dart:2', 'lib/b.dart:2']);
    });

    test('raises the severity above 20 files', () {
      expect(run([21]).single.severity, Severity.risk);
    });

    test('is silent without loops', () {
      expect(run([]), isEmpty);
    });
  });

  group('layer-direction', () {
    List<Finding> run(String from) => check(
      const LayerDirectionRule(),
      project(
        files: {from: "import '../ui/page.dart';"},
        code: {
          'viol': [
            {'a': from, 'b': 'lib/ui/page.dart', 'w': 'logic → interface'},
          ],
        },
      ),
    );

    test('notes an upward import between layer folders', () {
      expect(run('lib/logic/a.dart'), hasLength(1));
    });

    test('ignores a guess not backed by the folder', () {
      expect(run('lib/misc/a.dart'), isEmpty);
    });
  });

  group('complex-and-often-changed', () {
    test('reports a file over both thresholds', () {
      final context = project(code: _hot());
      expect(check(const ComplexAndOftenChangedRule(), context), hasLength(1));
    });

    test('ignores a rarely changed file', () {
      final context = project(code: _hot(changes: 7));
      expect(check(const ComplexAndOftenChangedRule(), context), isEmpty);
    });
  });

  group('hotspot-without-test', () {
    test('reports an untested hotspot', () {
      final context = project(code: _hot(), map: {'ntest': 3});
      expect(check(const HotspotWithoutTestRule(), context), hasLength(1));
    });

    test('accepts a tested hotspot', () {
      final context = project(code: _hot(tested: true), map: {'ntest': 3});
      expect(check(const HotspotWithoutTestRule(), context), isEmpty);
    });
  });

  group('no-tests', () {
    test('reports a project without test files', () {
      expect(check(const NoTestsRule(), project()), hasLength(1));
    });

    test('accepts one test file', () {
      final context = project(files: {'test/a_test.dart': ''});
      expect(check(const NoTestsRule(), context), isEmpty);
    });
  });

  group('unused-package', () {
    List<Finding> run(String source) => check(
      const UnusedPackageRule(),
      project(
        files: {
          'pubspec.yaml':
              'dependencies:\n  dio: any\n  sqlite3_flutter_libs: any',
          'lib/a.dart': source,
        },
        map: {
          'pk': [
            {'n': 'dio', 'imp': 0},
            {'n': 'sqlite3_flutter_libs', 'imp': 0},
          ],
        },
      ),
    );

    test('notes a package nothing imports, skipping native libraries', () {
      final finding = run('').single;
      expect(finding.detail, startsWith('dio is'));
      expect(places(finding), ['pubspec.yaml:2']);
    });

    test('ignores the platform implementation of a dependency', () {
      final context = project(
        files: {'lib/a.dart': "import 'package:camera/camera.dart';"},
        map: {
          'pk': [
            {'n': 'camera', 'imp': 1},
            {'n': 'camera_android', 'imp': 0},
          ],
        },
      );
      expect(check(const UnusedPackageRule(), context), isEmpty);
    });

    test('accepts a package that is only re-exported', () {
      expect(run("export 'package:dio/dio.dart';"), isEmpty);
    });
  });

  group('runRules', () {
    test('turns a throwing rule into a note and keeps going', () {
      final findings = runRules(
        project(),
        rules: [_BrokenRule(), const NoTestsRule()],
      );
      expect(findings.map((f) => f.rule), ['no-tests', 'internal-error']);
    });

    test('skips disabled rules', () {
      final findings = runRules(project(), disabled: {'no-tests'});
      expect(findings.where((f) => f.rule == 'no-tests'), isEmpty);
    });
  });

  group('unused-package symlink safety', () {
    test('does not follow symlinks inside lib/', () {
      final root = Directory.systemTemp.createTempSync('atlas_unused_root_');
      final outside = Directory.systemTemp.createTempSync('atlas_unused_out_');
      addTearDown(() {
        root.deleteSync(recursive: true);
        outside.deleteSync(recursive: true);
      });
      Directory('${root.path}/lib').createSync();
      File('${root.path}/lib/main.dart').writeAsStringSync('void main() {}\n');
      File(
        '${root.path}/pubspec.yaml',
      ).writeAsStringSync('name: sample\ndependencies:\n  foo: ^1.0.0\n');
      final target = File('${outside.path}/ext.dart')
        ..writeAsStringSync("import 'package:foo/foo.dart';\n");
      try {
        Link('${root.path}/lib/ext.dart').createSync(target.path);
      } on FileSystemException {
        return; // Symlinks may require elevated rights on Windows.
      }
      final context = RuleContext(
        ir: const [
          {'f': 'lib/main.dart', 'imports': <String>[]},
        ],
        map: const {
          'pk': [
            {'n': 'foo', 'v': '^1.0.0', 'dev': 0, 'imp': 0},
          ],
        },
        code: const {},
        projectRoot: root.path,
      );
      final findings = check(const UnusedPackageRule(), context);
      expect(findings.map((f) => f.rule), contains('unused-package'));
    });
  });
}
