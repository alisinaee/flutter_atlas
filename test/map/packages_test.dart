import 'package:test/test.dart';

import 'map_fixture.dart';

void main() {
  test('lists packages with category, dev flag and import counts', () {
    final map = mapOfProject({
      'pubspec.yaml': '''
name: demo
dependencies:
  flutter:
    sdk: flutter
  dio: ^5.0.0
  get: ^4.0.0
dev_dependencies:
  test: ^1.0.0
''',
      'lib/main.dart': "import 'package:dio/dio.dart';\nclass A {}\n",
    });

    final packages = {for (final p in listOf(map, 'pk')) p['n']: p};
    expect(packages.keys, containsAll(['dio', 'get', 'test']));
    expect(packages['dio']!['imp'], 1);
    expect(packages['dio']!['cat'], 'Network');
    expect(packages['dio']!['dev'], 0);
    expect(packages['get']!['imp'], 0);
    expect(packages['test']!['dev'], 1);
  });

  test('a never imported runtime package is a finding', () {
    final map = mapOfProject({
      'pubspec.yaml': 'name: demo\ndependencies:\n  get: ^4.0.0\n',
      'lib/main.dart': 'class A {}\n',
    });

    final finding = listOf(
      map,
      'find',
    ).singleWhere((f) => f['rule'] == 'package-not-imported');
    expect(finding['d'], 'get');
    expect(finding['f'], 'pubspec.yaml');
  });
}
