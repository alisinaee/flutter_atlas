import 'package:test/test.dart';

import '../map/map_fixture.dart';
import 'catalog_fixture.dart';

const _pubspec = 'name: demo\ndependencies:\n  get: ^4.6.0\n';

const _files = {
  'pubspec.yaml': _pubspec,
  'lib/words.dart': '''
const Map<String, String> german = {'hello': 'Hallo'};
const shared = <String, String>{'ok': 'OK'};

class Keys {
  static const bye = 'bye';
}
''',
  'lib/messages.dart': '''
import 'package:get/get.dart';
import 'words.dart';

class Messages extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
        'en_US': {
          'hello': 'Hello',
          Keys.bye: 'Bye',
          ...shared,
          'now': clock(),
        },
        'de_DE': german,
        'fa_IR': {'hello': 'سلام'},
      };
}
''',
  'lib/main.dart': '''
import 'package:get/get.dart';
import 'words.dart';

void main() => runApp(GetMaterialApp(home: HomeScreen()));

class HomeScreen extends StatelessWidget {
  Widget build(BuildContext context) => Column(children: [
    Text('hello'.tr),
    Text(Keys.bye.tr),
    Text('ok'.trParams({'a': 'b'})),
    Text('missing'.tr),
  ]);
}
''',
  'lib/plain.dart': "final x = 'hello'.tr;\n",
};

const _listed = [
  'lib/main.dart',
  'lib/messages.dart',
  'lib/plain.dart',
  'lib/words.dart',
];

void main() {
  test('reads the tables, spreads and constants of a Translations class', () {
    final catalog = catalogOf(_files, _listed);
    expect(catalog['langs'], ['en_US', 'de_DE', 'fa_IR']);
    expect(textsOf(catalog), {
      'hello': [
        {'en_US': 'Hello', 'de_DE': 'Hallo', 'fa_IR': 'سلام'},
        ['0:8'],
      ],
      'bye': [
        {'en_US': 'Bye'},
        ['0:9'],
      ],
      'ok': [
        {'en_US': 'OK'},
        ['0:10'],
      ],
    });
    expect(catalog['unres'], [
      {
        'f': 'lib/messages.dart',
        'l': 11,
        'why': 'translation entry cannot be read',
      },
    ]);
    // Neither table lines nor looked-up keys are texts written in code.
    expect(
      [for (final t in catalog['fixed']! as List) (t as Map)['s']],
      ['missing'],
    );
  });

  test('fills the map summary', () {
    final i18n = mapOfProject(_files)['i18n'] as Map;
    expect(i18n['total'], 3);
    expect(i18n['unused'], 0);
  });

  test('a Translations class without GetX is not a source of texts', () {
    final catalog = catalogOf({
      ..._files,
      'pubspec.yaml': 'name: demo\n',
    }, _listed);
    expect(catalog['keys'], isEmpty);
    final noImport = catalogOf(
      {
        'pubspec.yaml': _pubspec,
        'lib/a.dart': '''
class Messages extends Translations {
  get keys => {'en': {'a': 'b'}};
}
''',
      },
      ['lib/a.dart'],
    );
    expect(noImport['keys'], isEmpty);
  });
}
