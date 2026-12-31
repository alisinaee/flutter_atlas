import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/cli/cli_context.dart';
import 'package:flutter_atlas/src/cli/cli_runner.dart';
import 'package:flutter_atlas/src/scan/scan_service.dart';
import 'package:test/test.dart';

import 'fixture.dart';

const String _app =
    'name: app\ndependencies:\n  flutter:\n    sdk: flutter\n'
    '  core:\n  http:\n';

const Map<String, String> _files = {
  'pubspec.yaml': 'name: root\nworkspace: [app, broken, core]\n',
  'app/pubspec.yaml': _app,
  'app/lib/main.dart':
      "import 'package:flutter/material.dart';\n"
      "import 'package:core/api.dart';\n"
      "export 'package:core/gone.dart';\n"
      "import 'package:app/other.dart';\n"
      '\n'
      'void main() {}\n',
  'app/lib/other.dart': "import 'package:http/http.dart';\n",
  'broken/pubspec.yaml':
      'name: broken\ndependencies:\n  flutter:\n    sdk: flutter\n',
  'core/pubspec.yaml':
      'name: core\ndependencies:\n  flutter:\n    sdk: flutter\n',
  'core/lib/api.dart': 'class Api {}\n',
};

void main() {
  late Fixture fixture;
  late StringBuffer out;
  late StringBuffer err;

  setUp(() {
    fixture = Fixture(_files);
    out = StringBuffer();
    err = StringBuffer();
  });
  tearDown(() => fixture.dispose());

  Future<int> run(List<String> args) => runCli(
    args,
    context: CliContext(out: out, err: err),
  );

  test('code.ws lists members and the imports of them', () async {
    final atlas = await scanProject(fixture.path('app'));
    expect(atlas.code['ws'], {
      'kind': 'pub',
      'members': [
        {'n': 'root', 'p': '.'},
        {'n': 'app', 'p': 'app'},
        {'n': 'broken', 'p': 'broken'},
        {'n': 'core', 'p': 'core'},
      ],
      'imp': [
        [0, 2, 'core', 'lib/api.dart'],
        [0, 3, 'core'],
      ],
    });
  });

  test('there is no ws key outside a workspace', () async {
    final app = Fixture.app();
    addTearDown(app.dispose);
    final atlas = await scanProject(app.root);
    expect(atlas.code.containsKey('ws'), isFalse);
  });

  test('package: in deny_imports, at the import lines', () async {
    fixture.write(
      'app/flutter_atlas.yaml',
      'deny_imports:\n'
          '  - {from: "package:app", to: "package:core"}\n'
          '  - {from: "lib/**", to: "package:http"}\n'
          '  - {from: "package:core", to: "package:nope"}\n',
    );
    final atlas = await scanProject(fixture.path('app'));
    final denied = [
      for (final finding in atlas.findings)
        if (finding.rule == 'denied-import')
          [for (final e in finding.evidence) '${e.file}:${e.line}'],
    ];
    expect(denied, [
      ['lib/main.dart:2', 'lib/main.dart:3'],
      ['lib/other.dart:1'],
    ]);

    for (final command in ['validate', 'check']) {
      out.clear();
      err.clear();
      await run([command, fixture.path('app')]);
      final said = '$out$err';
      expect(said, contains('workspace member "nope"'), reason: command);
      expect(said, isNot(contains('member "core"')), reason: command);
      expect(said, isNot(contains('member "http"')), reason: command);
    }
  });

  test('scan --workspace writes every map and reports failures', () async {
    fixture.write('app/flutter_atlas.yaml', 'name: Shop App\n');
    expect(await run(['scan', '--workspace', fixture.root]), 2);
    for (final member in ['app', 'core']) {
      final folder = fixture.path('$member/.flutter_atlas');
      expect(File('$folder/atlas.json').existsSync(), isTrue);
      expect(File('$folder/atlas.html').existsSync(), isTrue);
    }
    expect(out.toString(), contains('== app (app)\nShop App:'));
    expect(out.toString(), contains('== core (core)'));
    expect(err.toString(), contains('Error: broken (broken):'));
    expect(err.toString(), contains('no lib/ folder'));
  });

  test('--json prints a list; a member path works too', () async {
    fixture.write('broken/lib/main.dart', 'void main() {}\n');
    expect(
      await run(['scan', '--workspace', '--json', fixture.path('core')]),
      0,
    );
    final list = jsonDecode(out.toString()) as List;
    expect(
      [for (final item in list) (item as Map)['path']],
      ['app', 'broken', 'core'],
    );
  });

  test('--out and a folder outside a workspace are errors', () async {
    expect(await run(['scan', '--workspace', '--out', 'x', fixture.root]), 2);
    expect(await run(['scan', '--workspace', '--open', fixture.root]), 2);
    expect(err.toString(), contains('--out cannot be used'));
    final app = Fixture.app();
    addTearDown(app.dispose);
    err.clear();
    expect(await run(['scan', '--workspace', app.root]), 2);
    expect(err.toString(), contains('not in a workspace'));
  });

  test('the error for a workspace root mentions --workspace', () async {
    expect(await run(['scan', fixture.root]), 2);
    expect(err.toString(), contains('scan --workspace'));
  });
}
