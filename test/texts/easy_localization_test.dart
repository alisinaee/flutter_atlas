import 'package:test/test.dart';

import '../map/map_fixture.dart';
import 'catalog_fixture.dart';

const _pubspec = 'name: demo\ndependencies:\n  easy_localization: ^3.0.0\n';

const _files = {
  'pubspec.yaml': _pubspec,
  'assets/translations/en.yaml': '''
home:
  title: Home
  unused: Nothing
items:
  one: One item
  other: Many items
''',
  'assets/translations/de-DE.yaml': 'home:\n  title: Start\n',
  'assets/sheets/words.csv':
      'key,en,de-DE\n'
      'greeting,"Hello, ""friend""\nand welcome",Hallo\n'
      '\n'
      'bye,Bye,\n',
  'assets/sheets/stock.csv': 'key,en\nsecret,No\n',
  'lib/main.dart': '''
import 'package:easy_localization/easy_localization.dart';

void main() => runApp(EasyLocalization(path: 'assets/translations'));
const sheet = 'assets/sheets/words.csv';

class HomeScreen extends StatelessWidget {
  Widget build(BuildContext context) => Column(children: [
    Text('home.title'.tr()),
    Text(tr('greeting')),
    Text(LocaleKeys.bye.tr()),
    Text('items'.plural(2)),
    Text(context.tr("home.title")),
  ]);
}
''',
};

void main() {
  test('reads YAML and the CSV file the code names, with their uses', () {
    final catalog = catalogOf(_files, ['lib/main.dart']);
    expect(catalog['langs'], ['en', 'de-DE']);
    expect(textsOf(catalog), {
      'home.title': [
        {'en': 'Home', 'de-DE': 'Start'},
        ['0:8', '0:12'],
      ],
      'home.unused': [
        {'en': 'Nothing'},
        <String>[],
      ],
      'items.one': [
        {'en': 'One item'},
        ['0:11'],
      ],
      'items.other': [
        {'en': 'Many items'},
        ['0:11'],
      ],
      'greeting': [
        {'en': 'Hello, "friend"\nand welcome', 'de-DE': 'Hallo'},
        ['0:9'],
      ],
      'bye': [
        {'en': 'Bye'},
        ['0:10'],
      ],
    });
  });

  test('counts them in the map summary', () {
    final i18n = mapOfProject(_files)['i18n'] as Map;
    expect(i18n['total'], 6);
    expect(i18n['ux'], ['home.unused']);
  });

  test('a CSV file without the package or a language header is not read', () {
    final without = catalogOf(
      {..._files, 'pubspec.yaml': 'name: demo\n'},
      ['lib/main.dart'],
    );
    expect(without['keys'], isEmpty);
    final plain = catalogOf(
      {
        'pubspec.yaml': _pubspec,
        'data/cities.csv': 'name,population\nOslo,700000\n',
        'lib/a.dart': "const c = 'data/cities.csv';",
      },
      ['lib/a.dart'],
    );
    expect(plain['keys'], isEmpty);
    expect(plain.containsKey('unres'), isFalse);
  });

  test('reports a CSV file with a quote that is never closed', () {
    final catalog = catalogOf(
      {
        'pubspec.yaml': _pubspec,
        'data/words.csv': 'key,en\na,b\nc,"d\ne,f\n',
        'lib/a.dart': "const c = 'data/words.csv';",
      },
      ['lib/a.dart'],
    );
    expect(catalog['keys'], isEmpty);
    expect(catalog['unres'], [
      {
        'f': 'data/words.csv',
        'l': 3,
        'why': 'translation file cannot be parsed',
      },
    ]);
  });
}
