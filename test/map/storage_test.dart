import 'package:test/test.dart';

import 'map_fixture.dart';

void main() {
  test('records shared preferences reads and writes with their keys', () {
    final map = mapOfProject({
      'pubspec.yaml': 'name: demo\n',
      'lib/store.dart': r'''
import 'package:shared_preferences/shared_preferences.dart';

class Store {
  Future<void> save(SharedPreferences prefs) async {
    await prefs.setString('token', 'x');
  }
  int? count(SharedPreferences prefs) => prefs.getInt('count');
}
''',
    });

    final ops = {for (final o in listOf(map, 'store')) o['op']: o};
    expect(ops['setString']!['k'], 'token');
    expect(ops['setString']!['c'], 'Store');
    expect(ops['setString']!['m'], 'save');
    expect(ops['getInt']!['k'], 'count');
    expect(ops['getInt']!['f'], 'lib/store.dart');
  });
}
