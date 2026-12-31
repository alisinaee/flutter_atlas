import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/cli/cli_context.dart';
import 'package:flutter_atlas/src/cli/cli_runner.dart';
import 'package:flutter_atlas/src/cli/skill_text.dart';
import 'package:flutter_atlas/src/scan/version.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../scan/fixture.dart';

void main() {
  late Fixture fixture;
  late StringBuffer out;
  late StringBuffer err;
  late List<String> opened;

  setUp(() {
    fixture = Fixture.app();
    out = StringBuffer();
    err = StringBuffer();
    opened = [];
  });
  tearDown(() => fixture.dispose());

  Future<int> run(List<String> args) => runCli(
    args,
    context: CliContext(
      out: out,
      err: err,
      launch: (path) async {
        opened.add(path);
        return true;
      },
    ),
  );

  String read(String relative) =>
      File(fixture.path(relative)).readAsStringSync();

  test('scan writes the map and report and suggests .gitignore', () async {
    expect(await run(['scan', fixture.root]), 0);
    expect(
      File(fixture.path('.flutter_atlas/atlas.json')).existsSync(),
      isTrue,
    );
    expect(read('.flutter_atlas/atlas.html'), contains("default-src 'none'"));
    expect(out.toString(), contains('files read without errors: 1 of 1'));
    expect(out.toString(), contains('.gitignore'));
    expect(File(fixture.path('.gitignore')).existsSync(), isFalse);
  });

  test('scan names the AI setup as the next step until it is done', () async {
    await run(['scan', fixture.root]);
    expect(
      out.toString(),
      contains('init-ai ${fixture.root} --tool claude --write'),
    );
    expect(opened, isEmpty);

    await run(['init-ai', fixture.root, '--tool', 'cursor', '--write']);
    out.clear();
    await run(['scan', fixture.root]);
    expect(out.toString(), contains('Report: '));
    expect(out.toString(), isNot(contains('init-ai')));
  });

  test('scan --open opens the report', () async {
    expect(await run(['scan', fixture.root, '--open']), 0);
    expect(opened, [p.join(fixture.root, '.flutter_atlas', 'atlas.html')]);
  });

  test('scan --open still succeeds when no browser starts', () async {
    final context = CliContext(out: out, err: err, launch: (_) async => false);
    final code = await runCli([
      'scan',
      fixture.root,
      '--open',
    ], context: context);
    expect(code, 0);
    expect(err.toString(), contains('atlas.html yourself'));
  });

  test('scan --json prints only JSON', () async {
    expect(await run(['scan', fixture.root, '--json', '--open']), 0);
    final summary = jsonDecode(out.toString()) as Map;
    expect(summary.keys, [
      'name',
      'commit',
      'dirty',
      'coverage',
      'findings',
      'map',
      'report',
    ]);
    expect(opened, hasLength(1));
  });

  test('--languages filters the report, not the saved map', () async {
    for (final language in ['en', 'de']) {
      File(fixture.path('lib/l10n/app_$language.arb'))
        ..createSync(recursive: true)
        ..writeAsStringSync('{"greeting": "greeting-$language"}');
    }

    expect(await run(['scan', fixture.root, '--languages', 'en,xx']), 0);

    expect(err.toString(), contains('no translations for xx'));
    expect(err.toString(), contains('Available: de, en.'));
    final page = read('.flutter_atlas/atlas.html');
    expect(page, contains('greeting-en'));
    expect(page, isNot(contains('greeting-de')));
    expect(page, contains('"omitted":["de"]'));
    expect(read('.flutter_atlas/atlas.json'), contains('greeting-de'));
  });

  test('--languages that match nothing stop with exit 2', () async {
    expect(await run(['scan', fixture.root, '--languages', 'xx']), 2);
    expect(err.toString(), contains('No language matches --languages'));
    expect(
      File(fixture.path('.flutter_atlas/atlas.html')).existsSync(),
      isFalse,
    );
  });

  test('open goes to a file through a redirect page', () async {
    await run(['scan', fixture.root]);
    expect(await run(['open', fixture.root, '--file', 'lib/main.dart']), 0);
    expect(opened.single, endsWith('open.html'));
    expect(
      read('.flutter_atlas/open.html'),
      contains('atlas.html#file=lib%2Fmain.dart'),
    );
  });

  test('check exits 0, 1 or 2 and honours a baseline', () async {
    expect(await run(['check', fixture.root]), 0);
    expect(await run(['check', fixture.root, '--fail-on', 'risk']), 1);
    expect(await run(['check', fixture.root, '--write-baseline']), 0);
    fixture.write('lib/main.dart', '\n\n// moved\n${Fixture.mainDart}');
    final baseline = fixture.path('flutter_atlas_baseline.json');
    expect(
      await run([
        'check',
        fixture.root,
        '--fail-on',
        'note',
        '--baseline',
        baseline,
      ]),
      0,
    );
    expect(await run(['check', '${fixture.root}/nothing']), 2);
    expect(await run(['check', '--fail-on', 'nope']), 2);
    expect(await run(['nonsense']), 2);
  });

  test('check prints GitHub annotations', () async {
    await run([
      'check',
      fixture.root,
      '--fail-on',
      'risk',
      '--format',
      'github',
    ]);
    expect(
      out.toString(),
      contains('::warning file=lib/main.dart,line=10,title=empty-handler%3A'),
    );
  });

  test('errors are one sentence, with the stack only on --verbose', () async {
    expect(await run(['diff', 'missing.json']), 2);
    expect(err.toString().trim().split('\n'), hasLength(1));
    err.clear();
    await run(['diff', 'missing.json', '--verbose']);
    expect(err.toString(), contains('#0'));
  });

  test('init-ai writes nothing without --write', () async {
    expect(await run(['init-ai', fixture.root]), 0);
    expect(File(fixture.path('.mcp.json')).existsSync(), isFalse);
    expect(out.toString(), contains('[mcp_servers.flutter-atlas]'));
  });

  test('init-ai merges and never overwrites', () async {
    fixture
      ..write('.cursor/mcp.json', '{"mcpServers":{"other":{}},"keep":1}')
      ..write('.codex/config.toml', 'model = "x"\n')
      ..write('.gemini/settings.json', '// comment\n{}')
      ..write('.claude/skills/flutter-atlas/SKILL.md', 'mine');
    for (final tool in ['cursor', 'codex', 'gemini', 'claude']) {
      expect(
        await run(['init-ai', fixture.root, '--tool', tool, '--write']),
        0,
      );
    }
    final cursor = jsonDecode(read('.cursor/mcp.json')) as Map;
    expect(cursor['keep'], 1);
    expect(cursor['mcpServers'], containsPair('other', isEmpty));
    expect(cursor['mcpServers'], contains('flutter-atlas'));
    expect(read('.codex/config.toml'), startsWith('model = "x"\n'));
    expect(read('.codex/config.toml'), contains('[mcp_servers.flutter-atlas]'));
    expect(read('.gemini/settings.json'), '// comment\n{}');
    expect(read('.claude/skills/flutter-atlas/SKILL.md'), 'mine');

    final before = read('.codex/config.toml');
    await run(['init-ai', fixture.root, '--tool', 'codex', '--write']);
    expect(read('.codex/config.toml'), before);
  });

  test('the embedded skill equals the plugin skill', () {
    expect(
      skillText,
      File('ai/skills/flutter-atlas/SKILL.md').readAsStringSync(),
    );
  });

  test('the version equals pubspec.yaml', () {
    final pubspec = loadYaml(File('pubspec.yaml').readAsStringSync()) as Map;
    expect(toolVersion, pubspec['version']);
  });
}
