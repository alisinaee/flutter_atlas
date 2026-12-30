import 'package:test/test.dart';

import 'map_fixture.dart';

void main() {
  test(
    'an accessor of a fixed key lists its callers, a home its condition',
    () {
      final map = mapOfProject({
        'lib/main.dart': '''
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

bool signedIn = false;

void main() => runApp(MaterialApp(home: signedIn ? HomeScreen() : Login()));

class Session {
  Session(this.prefs);
  final SharedPreferences prefs;
  String? get token => prefs.getString('token');
}

class HomeScreen extends StatelessWidget {
  HomeScreen();
  @override
  Widget build(BuildContext context) =>
      Text(Session(context.read<SharedPreferences>()).token ?? '');
}

class Login extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Text('in');
}
''',
      });
      final store = listOf(map, 'store').single;
      expect(store['k'], 'token');
      expect((store['by'] as List).map((u) => (u as Map)['c']), ['HomeScreen']);
      final starts = {for (final e in listOf(map, 'ext')) e['b']: e['if']};
      expect(starts, {'HomeScreen': 'signedIn', 'Login': '!(signedIn)'});
    },
  );
}
