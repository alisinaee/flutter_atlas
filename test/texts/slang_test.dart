import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../map/map_fixture.dart';
import 'catalog_fixture.dart';

const _pubspec = 'name: demo\ndependencies:\n  slang: ^4.0.0\n';

const _files = {
  'pubspec.yaml': _pubspec,
  'slang.yaml': 'base_locale: en\ninput_directory: lib/i18n\n',
  'lib/i18n/strings.i18n.json':
      '{"home":{"title":"Home","unused":"Nothing"},'
      '"apples":{"one":"One apple","other":"Many apples"},'
      '"hello(rich)":"Hello","@home":"meta"}',
  'lib/i18n/strings_de.i18n.yaml': 'home:\n  title: Start\n',
  'lib/main.dart': '''
import 'i18n/strings.g.dart';

class HomeScreen extends StatelessWidget {
  Widget build(BuildContext context) => Column(children: [
    Text(t.home.title),
    Text(context.t.apples(n: 2)),
    Text(Translations.of(context).hello.toString()),
    // t.home.unused
    Text(widget.t.home.unused),
  ]);
}
''',
  'lib/other.dart': '''
void f(Task t) {
  t.home.title;
}
''',
};

void main() {
  test('reads Slang files and links exactly the places that use them', () {
    final catalog = catalogOf(_files, ['lib/main.dart', 'lib/other.dart']);
    expect(catalog['langs'], ['en', 'de']);
    expect(textsOf(catalog), {
      'home.title': [
        {'en': 'Home', 'de': 'Start'},
        ['0:5'],
      ],
      'home.unused': [
        {'en': 'Nothing'},
        <String>[],
      ],
      'apples': [
        {'en': 'Many apples'},
        ['0:6'],
      ],
      'hello': [
        {'en': 'Hello'},
        ['0:7'],
      ],
    });
    expect(catalog.containsKey('unres'), isFalse);
  });

  test('fills the map summary and the screen keys', () {
    final map = mapOfProject({
      ..._files,
      'lib/app.dart': 'void main() => runApp(MaterialApp(home: HomeScreen()));',
    });
    final i18n = map['i18n'] as Map;
    expect(i18n['total'], 4);
    expect(i18n['ux'], ['home.unused']);
    final screen = listOf(map, 'screens').single;
    expect(screen['keys'], 3);
    expect(screen['k10'], ['apples', 'hello', 'home.title']);
  });

  test('reads namespaces, folders, build.yaml and a renamed accessor', () {
    final catalog = catalogOf(
      {
        'pubspec.yaml': _pubspec,
        'build.yaml': r'''
targets:
  $default:
    builders:
      slang_build_runner:
        options:
          base_locale: fr
          namespaces: true
          translate_var: tr
''',
        'assets/i18n/error_page.i18n.json': '{"title":"Erreur"}',
        'assets/i18n/error_page_de.i18n.json': '{"title":"Fehler"}',
        'assets/i18n/it/error_page.i18n.json': '{"title":"Errore"}',
        'lib/a.dart': '''
import 'i18n/strings.g.dart';
final a = tr.errorPage.title;
''',
      },
      ['lib/a.dart'],
    );
    expect(textsOf(catalog), {
      'errorPage.title': [
        {'fr': 'Erreur', 'de': 'Fehler', 'it': 'Errore'},
        ['0:2'],
      ],
    });
  });

  test('ignores the files when the project does not depend on Slang', () {
    final catalog = catalogOf(
      {..._files, 'pubspec.yaml': 'name: demo\n'},
      ['lib/main.dart'],
    );
    expect(catalog['keys'], isEmpty);
  });

  test('reports broken and oversized files and skips links out', () {
    final outside = Directory.systemTemp.createTempSync('outside');
    addTearDown(() => outside.deleteSync(recursive: true));
    File(p.join(outside.path, 'x.i18n.json')).writeAsStringSync('{"s":"x"}');
    final catalog = catalogOf(
      {
        'pubspec.yaml': _pubspec,
        'lib/i18n/en.i18n.json': '{\n"a": "b",\n oops}',
        'lib/i18n/de.i18n.yaml': 'a: [\n',
        'lib/i18n/fr.i18n.json': '{"a":"${'x' * (3 * 1024 * 1024)}"}',
        'lib/a.dart': '',
      },
      ['lib/a.dart'],
      (root) {
        Link(
          p.join(root, 'lib/i18n/it.i18n.json'),
        ).createSync(p.join(outside.path, 'x.i18n.json'));
        Link(p.join(root, 'assets')).createSync(outside.path);
      },
    );
    expect(catalog['keys'], isEmpty);
    expect(
      [
        for (final u in catalog['unres']! as List)
          '${(u as Map)['f']}:${u['l']}',
      ],
      [
        'lib/i18n/de.i18n.yaml:2',
        'lib/i18n/en.i18n.json:3',
        'lib/i18n/fr.i18n.json:1',
      ],
    );
  });
}
