import 'dart:io';

import 'package:flutter_atlas/src/code/code_map.dart';
import 'package:flutter_atlas/src/health/context.dart';
import 'package:flutter_atlas/src/ir/ir_extractor.dart';
import 'package:flutter_atlas/src/map/map_builder.dart';
import 'package:flutter_atlas/src/scan/parsed_sources.dart';
import 'package:flutter_atlas/src/texts/text_catalog.dart';
import 'package:flutter_atlas/src/types/project.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory root;

  void write(String path, String content) => File(p.join(root.path, path))
    ..createSync(recursive: true)
    ..writeAsStringSync(content);

  setUp(() {
    root = Directory.systemTemp.createTempSync('flutter_atlas_sources_');
    addTearDown(() => root.deleteSync(recursive: true));
    write('pubspec.yaml', 'name: app\n');
    write('lib/main.dart', 'class Home {}\nvoid main() { if (true) {} }\n');
  });

  test('holds hand-written files only, ordered by path', () {
    write('lib/a.dart', 'class A {}');
    write('lib/a.g.dart', 'class G {}');
    write('lib/a.freezed.dart', 'class F {}');
    write('lib/l10n/l.dart', 'class L {}');
    write('lib/note.txt', 'x');

    final sources = ParsedSources.load(root.path);

    expect(
      [for (final f in sources.files) f.path],
      ['lib/a.dart', 'lib/main.dart'],
    );
    expect(sources.content('lib/a.g.dart'), isNull);
  });

  test('an unreadable file is kept for the IR and skipped by the types', () {
    File(p.join(root.path, 'lib', 'bad.dart')).writeAsBytesSync([0xff, 0xfe]);

    final sources = ParsedSources.load(root.path);

    expect(sources['lib/bad.dart']!.result, isNull);
    final bad = extractIr(root.path, sources: sources).first;
    expect(bad['f'], 'lib/bad.dart');
    expect(bad['err'], 1);
    expect(bad['readError'], isNotNull);
    final project = Project.load(root.path, sources: sources);
    expect([for (final u in project.units) u.path], ['lib/main.dart']);
  });

  test('every stage works from the one snapshot, not from disk', () {
    final sources = ParsedSources.load(root.path);
    final shared = sources['lib/main.dart']!.result!;
    write('lib/main.dart', 'class Changed {}\n');

    final ir = extractIr(root.path, sources: sources);
    expect('${ir.single['classes']}', contains('Home'));

    final project = Project.load(root.path, sources: sources);
    expect(project.units.single.unit, same(shared.unit));

    final context = RuleContext(
      ir: ir,
      map: const {},
      code: const {},
      projectRoot: root.path,
      sources: sources,
    );
    expect(context.parseFile('lib/main.dart'), same(shared));
    expect(context.readFile('lib/main.dart'), shared.content);

    final code = buildCodeMap(
      ir: ir,
      map: const {},
      projectRoot: root.path,
      sources: sources,
    );
    expect(((code['files']! as List).single as Map)['x'], 1);
  });

  test('the text catalog reads the snapshot', () {
    write('assets/translations/en.json', '{"title": "Title"}');
    write('lib/main.dart', 'final a = l10n.title;\n');
    final sources = ParsedSources.load(root.path);
    write('lib/main.dart', '');

    final texts = buildTextCatalog(
      projectRoot: root.path,
      files: ['lib/main.dart'],
      ir: extractIr(root.path, sources: sources),
      parsed: sources,
    );

    final key = (texts['keys']! as List).single as Map;
    expect(key['u'], [
      [0, 1],
    ]);
  });

  test('the map uses a commit the caller already read', () {
    final map = buildMap(
      ir: extractIr(root.path),
      projectRoot: root.path,
      info: const ProjectInfo(
        name: 'app',
        repo: '',
        description: '',
        commit: 'abc123',
      ),
    );

    expect('$map', contains('abc123'));
  });
}
