import 'package:flutter_atlas/flutter_atlas.dart';
import 'package:flutter_atlas/src/scan/git_info.dart';
import 'package:test/test.dart';

import 'fixture.dart';

Matcher _failsWith(String text) => throwsA(
  isA<AtlasException>().having((e) => e.message, 'message', contains(text)),
);

void main() {
  late Fixture fixture;
  tearDown(() => fixture.dispose());

  test('scans a project and hashes its files', () async {
    fixture = Fixture.app();
    final atlas = await scanProject(fixture.root);
    expect(atlas.meta.package, 'tiny');
    expect(atlas.meta.fileHashes.keys, contains('lib/main.dart'));
    expect(atlas.findings.map((f) => f.rule), contains('empty-handler'));
  });

  test('applies name, exclude, overrides and rules from the config', () async {
    fixture = Fixture.app()
      ..write('lib/gen/extra.dart', 'class Extra {}\n')
      ..write('flutter_atlas.yaml', '''
name: Shown
exclude: ['lib/gen/**']
areas: {'lib/main.dart': boot}
layers: {'lib/*.dart': data}
rules: {empty-handler: off}
''');
    final atlas = await scanProject(fixture.root);
    final files = atlas.code['files']! as List;
    expect(atlas.meta.name, 'Shown');
    expect(files, hasLength(1));
    expect(files.single, containsPair('a', 'boot'));
    expect(files.single, containsPair('y', 'data'));
    expect(atlas.findings.map((f) => f.rule), isNot(contains('empty-handler')));
  });

  test('warns about unknown keys, layers and rules', () {
    fixture = Fixture();
    final config = AtlasConfig.parse(
      'colour: red\nlayers: {a: nowhere}\nrules: {nope: off}\n',
    );
    expect(config.warnings, hasLength(3));
  });

  test('says when there is no Flutter project', () async {
    fixture = Fixture({'readme.md': 'x'});
    await expectLater(scanProject(fixture.root), _failsWith('No Flutter'));
  });

  test('lists the Flutter packages of a monorepo', () async {
    fixture = Fixture({
      'pubspec.yaml': 'name: root\n',
      'apps/one/pubspec.yaml': Fixture.pubspec,
      'packages/pure/pubspec.yaml': 'name: pure\n',
    });
    await expectLater(scanProject(fixture.root), _failsWith('apps/one'));
  });

  test('normalises remote addresses and drops credentials', () {
    const expected = 'https://github.com/owner/repo';
    for (final remote in [
      'git@github.com:owner/repo.git',
      'ssh://git@github.com:22/owner/repo.git',
      'https://user:secret@github.com/owner/repo.git',
      'http://github.com/owner/repo',
    ]) {
      expect(normalizeRemoteUrl(remote), expected, reason: remote);
    }
    expect(normalizeRemoteUrl('/srv/git/repo.git'), isNull);
    expect(normalizeRemoteUrl(r'C:\repos\app'), isNull);
    fixture = Fixture();
  });
}
