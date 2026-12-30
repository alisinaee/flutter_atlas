import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/flutter_atlas.dart';
import 'package:flutter_atlas/src/cli/cli_context.dart';
import 'package:flutter_atlas/src/cli/cli_runner.dart';
import 'package:flutter_atlas/src/mcp/notes_store.dart';
import 'package:flutter_atlas/src/scan/saved_map.dart';
import 'package:flutter_atlas/src/serve/report_session.dart';
import 'package:flutter_atlas/src/serve/source_watcher.dart';
import 'package:test/test.dart';

import '../scan/fixture.dart';

const String _overrides = '''
{"schema": 1,
 "screens": [{"id": "Home", "action": "enrich", "description": "The only page",
   "evidence": {"file": "lib/main.dart", "line": 5,
     "text": "class Home extends StatelessWidget {"},
   "reason": "Not visible in the code"}],
 "suppressions": [{"id": "empty-handler|lib/main.dart|",
   "reason": "Placeholder button"}]}
''';

const String _view = '''
{"schema": 1, "id": "payments", "title": "Payment flows",
 "blocks": [{"type": "markdown", "content": "Read me"}]}
''';

void main() {
  late Fixture fixture;
  late StringBuffer out;
  late StringBuffer err;

  setUp(() => fixture = Fixture.app());
  tearDown(() => fixture.dispose());

  Future<int> run(List<String> args) {
    out = StringBuffer();
    err = StringBuffer();
    return runCli(
      args,
      context: CliContext(out: out, err: err),
    );
  }

  String read(String relative) =>
      File(fixture.path(relative)).readAsStringSync();

  Map<String, Object?> jsonOut() =>
      jsonDecode(out.toString()) as Map<String, Object?>;

  void addLayers() {
    fixture
      ..write('lib/data/api.dart', 'class Api {}\n')
      ..write(
        'lib/domain/order.dart',
        "import 'package:tiny/data/api.dart';\nclass Order { Api? api; }\n",
      );
  }

  test('check fails on a denied import with default flags', () async {
    addLayers();
    await run(['check', fixture.root, '--json']);
    final before = out.toString();
    expect(await run(['check', fixture.root]), 0);
    expect(before, isNot(contains('denied-import')));

    fixture.write(
      'flutter_atlas.yaml',
      'deny_imports:\n  - {from: domain, to: data}\n  - {from: domian, to: data}\n',
    );
    expect(await run(['check', fixture.root]), 1);
    expect(out.toString(), contains('lib/domain/order.dart:1'));
    expect(err.toString(), contains('"domian" is not a layer'));
  });

  test('check leaves out suppressed findings and counts them', () async {
    await run(['check', fixture.root, '--json', '--fail-on', 'note']);
    final all = jsonOut()['total']! as int;
    expect(jsonOut(), isNot(contains('suppressed')));

    fixture.write('flutter_atlas/overrides.json', _overrides);
    await run(['check', fixture.root, '--json', '--fail-on', 'note']);
    expect(jsonOut()['total'], all - 1);
    expect(jsonOut()['suppressed'], 1);
    expect(out.toString(), isNot(contains('empty-handler')));
    await run(['check', fixture.root, '--fail-on', 'note']);
    expect(out.toString(), contains('1 suppressed'));
    for (final format in ['github', 'sarif']) {
      await run([
        'check',
        fixture.root,
        '--fail-on',
        'note',
        '--format',
        format,
      ]);
      expect(out.toString(), isNot(contains('empty-handler: ')));
      expect(out.toString(), isNot(contains('"ruleId":"empty-handler"')));
    }

    await run(['check', fixture.root, '--write-baseline']);
    expect(out.toString(), contains('1 suppressed left out'));
    expect(
      read('flutter_atlas_baseline.json'),
      isNot(contains('empty-handler')),
    );
  });

  test('stale and broken overrides warn on stderr', () async {
    fixture.write(
      'flutter_atlas/overrides.json',
      _overrides.replaceFirst('class Home extends', 'class Gone extends'),
    );
    await run(['check', fixture.root]);
    expect(err.toString(), contains('flutter_atlas/overrides.json screens[0]'));
    fixture.write('flutter_atlas/overrides.json', '{');
    await run(['check', fixture.root]);
    expect(err.toString(), contains('not valid JSON'));
  });

  test('atlas.json does not depend on overrides; the page does', () async {
    Object? saved() {
      final json = jsonDecode(read('.flutter_atlas/atlas.json')) as Map;
      (json['meta'] as Map).remove('generatedAt');
      return jsonEncode(json);
    }

    expect(await run(['scan', fixture.root]), 0);
    final without = saved();
    expect(read('.flutter_atlas/atlas.html'), isNot(contains('"project":')));
    fixture.write('flutter_atlas/overrides.json', _overrides);
    expect(await run(['scan', fixture.root]), 0);
    expect(saved(), without);
    final page = read('.flutter_atlas/atlas.html');
    expect(page, contains('The only page'));
    expect(page, contains('"project":'));
  });

  test('scan, render and serve give the same page', () async {
    fixture
      ..write('flutter_atlas/overrides.json', _overrides)
      ..write('flutter_atlas/views/payments.json', _view)
      ..write(
        'flutter_atlas.yaml',
        'panel: {landing: overview, order: ["custom:payments"]}\n',
      )
      ..write('lib/l10n/app_en.arb', '{"hi": "hi-en"}')
      ..write('lib/l10n/app_de.arb', '{"hi": "hi-de"}');
    NotesStore(fixture.root).addNote(text: 'Remember the milk');

    expect(await run(['scan', fixture.root]), 0);
    final scanned = read('.flutter_atlas/atlas.html');
    expect(scanned, contains('"panel":{"landing":"overview","hiddenTabs":[]'));
    expect(scanned, contains('Remember the milk'));
    expect(err.toString(), isEmpty);

    File(fixture.path('.flutter_atlas/atlas.html')).deleteSync();
    expect(await run(['render', fixture.root]), 0);
    expect(err.toString(), isEmpty);
    expect(read('.flutter_atlas/atlas.html'), scanned);

    // Serve scans itself, so only the time of its scan differs.
    final served = (await ReportSession(fixture.root).refresh()).html;
    final time = RegExp('"generatedAt":"[^"]*"');
    expect(served.replaceAll(time, ''), scanned.replaceAll(time, ''));

    expect(await run(['render', fixture.root, '--languages', 'en']), 0);
    expect(read('.flutter_atlas/atlas.html'), isNot(contains('hi-de')));
  });

  test('render needs a saved map and warns when it is old', () async {
    expect(await run(['render', fixture.root]), 2);
    expect(err.toString(), contains('flutter_atlas scan'));
    await run(['scan', fixture.root]);
    fixture.write('lib/more.dart', 'class More {}\n');
    expect(await run(['render', fixture.root]), 0);
    expect(err.toString(), contains('changed since the map was written'));
  });

  test('a linked notes file is not read into the page', () async {
    fixture.write(
      'secret.json',
      '{"notes": [{"id": "1", "text": "TOPSECRET"}]}',
    );
    Directory(fixture.path('.flutter_atlas')).createSync();
    Link(
      fixture.path('.flutter_atlas/notes.json'),
    ).createSync(fixture.path('secret.json'));
    expect(await run(['scan', fixture.root]), 0);
    expect(err.toString(), contains('symbolic link'));
    expect(read('.flutter_atlas/atlas.html'), isNot(contains('TOPSECRET')));
  });

  test('serve scans only when sources or scan settings change', () async {
    final session = ReportSession(fixture.root);
    final watcher = SourceWatcher(fixture.root, () async {});
    final first = (await session.refresh()).html;

    var seen = watcher.fingerprint();
    final sources = sourceFingerprint(fixture.root);
    fixture.write('flutter_atlas/views/payments.json', _view);
    expect(watcher.fingerprint(), isNot(seen));
    expect(sourceFingerprint(fixture.root), sources);
    expect((await session.refresh()).html, isNot(first));
    expect(session.scans, 1);

    fixture.write('flutter_atlas.yaml', 'panel: {hidden_tabs: [packages]}\n');
    expect(
      (await session.refresh()).html,
      contains('"hiddenTabs":["packages"]'),
    );
    expect(session.scans, 1);

    fixture.write('flutter_atlas.yaml', 'name: Other\n');
    expect((await session.refresh()).html, contains('Other'));
    expect(session.scans, 2);

    seen = watcher.fingerprint();
    fixture.write('lib/more.dart', 'class More {}\n');
    expect(watcher.fingerprint(), isNot(seen));
    await session.refresh();
    expect(session.scans, 3);

    fixture.write('flutter_atlas/views/broken.json', '{');
    expect((await session.refresh()).warnings.single, contains('broken.json'));
  });

  test('validate exits 0, 1 or 2 and does not write a map', () async {
    expect(await run(['validate', fixture.root]), 0);
    expect(out.toString(), contains('No problems found.'));
    expect(Directory(fixture.path('.flutter_atlas')).existsSync(), isFalse);

    fixture.write('flutter_atlas.yaml', '''
nav_helpers:
  - {call: Nope.open, target_arg: 0, route_kind: push}
deny_imports:
  - {from: "area:nowhere", to: data}
panel:
  landing: nothing
  hidden_tabs: [coverage, "custom:payments"]
colour: red
''');
    expect(await run(['validate', fixture.root, '--json']), 1);
    final text = out.toString();
    for (final expected in [
      'Unknown key',
      'matched no call',
      'no area',
      'nothing',
      'cannot be hidden',
      'custom:payments',
    ]) {
      expect(text, contains(expected));
    }
    expect(jsonOut()['ok'], isFalse);

    fixture
      ..write('flutter_atlas/views/payments.json', _view)
      ..write('flutter_atlas.yaml', 'panel: {order: ["custom:payments"]}\n');
    expect(await run(['validate', fixture.root]), 0);

    fixture.write('flutter_atlas.yaml', ': [');
    expect(await run(['validate', fixture.root]), 2);
  });

  test('inspect reads the saved map', () async {
    Future<int> inspect(List<String> args) =>
        run(['inspect', ...args, '--project', fixture.root]);

    expect(await inspect(['screens']), 2);
    expect(err.toString(), contains('Run "flutter_atlas scan" first'));
    fixture.write(
      'lib/go.dart',
      "import 'package:flutter/material.dart';\n"
          'void go(BuildContext c, String name) => Navigator.pushNamed(c, name);\n',
    );
    await run(['scan', fixture.root]);

    expect(await inspect(['screens']), 0);
    expect(out.toString(), contains('Home'));
    expect(out.toString(), contains('1 screens'));
    expect(err.toString(), isEmpty);
    expect(await inspect(['screens', 'Home', '--json']), 0);
    expect((jsonOut()['item']! as Map)['file'], 'lib/main.dart');
    expect(await inspect(['findings', '--json']), 0);
    expect(jsonOut()['count'], greaterThan(0));
    expect(await inspect(['gaps', '--json']), 0);
    expect(jsonOut()['coverage'], contains('routes'));
    expect(out.toString(), contains('"file":"lib/go.dart","line":2'));
    expect(await inspect(['screens', 'Nope']), 2);
    expect(await inspect(['nonsense']), 2);

    fixture.write('lib/more.dart', 'class More {}\n');
    expect(await inspect(['screens', '--json']), 0);
    expect(err.toString(), contains('out of date'));
    expect(jsonOut()['stale'], isTrue);
  });

  test('AtlasView is typed and read-only', () async {
    addLayers();
    final view = AtlasView(await scanProject(fixture.root));
    expect(view.screens.single.id, 'Home');
    expect(view.screens.single.evidence.file, 'lib/main.dart');
    expect(
      [
        for (final i in view.imports)
          if (i.from.layer == 'domain' && i.to.layer == 'data') i.to.path,
      ],
      ['lib/data/api.dart'],
    );
    expect(() => view.files.clear(), throwsUnsupportedError);
  });

  test('explain does not print a secret of the scanned code', () async {
    // Joined here so that secret scanners do not flag this file.
    final secret = ['hunter2', 'hunter2'].join('-');
    fixture.write(
      'lib/login.dart',
      "void login() => connect(password: '$secret');\n",
    );
    final code = await run([
      'explain',
      'lib/login.dart:1',
      '--project',
      fixture.root,
    ]);
    expect(code, 0);
    expect(out.toString(), contains('connect('));
    expect(out.toString(), isNot(contains(secret)));
  });

  test('AtlasView skips entries without evidence and ignores bad imports', () {
    final atlas = Atlas(
      meta: AtlasMeta(
        name: 'Bad',
        package: 'bad',
        generatedAt: DateTime.utc(2026, 12, 30),
        toolVersion: '0.1.0',
      ),
      map: const {
        'screens': [
          {'id': 'MissingEvidence'},
          {'id': 'BadLine', 'f': 'lib/a.dart', 'l': 0},
          {'id': 'Good', 'f': 'lib/a.dart', 'l': 3},
        ],
        'edges': [
          {'a': 'Good', 'b': 'Good'},
          {'a': 'Good', 'b': 'Good', 'f': 'lib/a.dart', 'l': 4},
        ],
        'api': [
          {'v': 'GET', 'u': '/x'},
          {'v': 'GET', 'u': '/y', 'f': 'lib/a.dart', 'l': 5},
        ],
      },
      code: const {
        'files': [
          {'f': 'lib/a.dart', 'a': 'core', 'y': 'domain'},
        ],
        'imp': [
          [0, 99],
          [-1, 0],
          [0, 0],
        ],
      },
      findings: const [],
    );

    final view = AtlasView(atlas);
    expect(view.screens.map((s) => s.id), ['Good']);
    expect(view.edges, hasLength(1));
    expect(view.apiCalls.map((a) => a.url), ['/y']);
    expect(view.imports, hasLength(1));
  });

  test('isSavedMapStale does not traverse a symlinked lib directory', () async {
    final temp = Directory.systemTemp.createTempSync('atlas_sym_lib_');
    final outside = Directory.systemTemp.createTempSync('atlas_outside_lib_');
    addTearDown(() {
      temp.deleteSync(recursive: true);
      outside.deleteSync(recursive: true);
    });
    File('${outside.path}/extra.dart').writeAsStringSync('void x() {}\n');
    try {
      Link('${temp.path}/lib').createSync(outside.path);
    } on FileSystemException {
      return; // Symlinks may require elevated rights on Windows.
    }
    final atlas = Atlas(
      meta: AtlasMeta(
        name: 'Sym',
        package: 'sym',
        generatedAt: DateTime.utc(2026, 12, 30),
        toolVersion: '0.1.0',
      ),
      map: const {},
      code: const {},
      findings: const [],
    );
    expect(isSavedMapStale(atlas, temp.path, AtlasConfig()), isFalse);
  });
}
