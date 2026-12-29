import 'package:test/test.dart';

import 'map_fixture.dart';

const _pubspec = 'name: demo\n';

const _screens = r'''
import 'package:flutter/material.dart';

class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key});
  @override
  Widget build(BuildContext context) => const Text('d');
}
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) => const Text('s');
}
''';

String _home(String callbacks) => '''
class HomeTabScreen extends StatelessWidget {
  const HomeTabScreen({super.key});
  @override
  Widget build(BuildContext context) => Column(children: [
$callbacks
  ]);
}
''';

Map<String, Object?> _build(String callbacks, {String extra = ''}) =>
    mapOfProject({
      'pubspec.yaml': _pubspec,
      'lib/main.dart': '$_screens\n$extra\n${_home(callbacks)}',
    });

void main() {
  test('a Navigator.push of a widget makes a pushed screen and an edge', () {
    final map = _build('''
    TextButton(
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const SettingsScreen()),
      ),
      child: const Text('Settings'),
    ),
''');

    final screens = {for (final s in listOf(map, 'screens')) s['id']: s};
    expect(screens['HomeTabScreen']!['kind'], 'tab');
    expect(screens['SettingsScreen']!['kind'], 'pushed');
    expect(screens['SettingsScreen']!['route'], 'opened in place');

    final edge = listOf(map, 'edges').single;
    expect(edge['a'], 'HomeTabScreen');
    expect(edge['b'], 'SettingsScreen');
    expect(edge['how'], 'push');
    expect(edge['txt'], 'Settings');
    expect(edge['on'], 'TextButton.onPressed');
  });

  test('named routes and go_router paths stay unresolved with evidence', () {
    final map = _build('''
    TextButton(onPressed: () => Navigator.pushNamed(context, '/detail'), child: const Text('a')),
    TextButton(onPressed: () => context.go('/profile'), child: const Text('b')),
''');

    final unresolved = listOf(map, 'unres');
    expect(unresolved.map((u) => u['x']), [
      "context '/detail'",
      "'/profile'",
    ]);
    expect(unresolved.every((u) => u['w'] == 'HomeTabScreen'), isTrue);
    expect(unresolved.every((u) => u['f'] == 'lib/main.dart'), isTrue);
    expect(listOf(map, 'edges'), isEmpty);
  });

  test('a push wrapper passing a widget resolves to that widget', () {
    final map = _build(
      '''
    TextButton(onPressed: () => Nav.pushPage(context, const DetailScreen()), child: const Text('a')),
''',
      extra: r'''
class Nav {
  static void pushPage(BuildContext c, Widget w) {
    Navigator.of(c).push(MaterialPageRoute(builder: (_) => w));
  }
}
''',
    );

    final screens = {for (final s in listOf(map, 'screens')) s['id']: s};
    expect(screens['DetailScreen']?['kind'], 'pushed');
  });

  test('a push wrapper called with a non-widget argument is unresolved', () {
    final map = _build(
      '''
    TextButton(onPressed: () => Nav.pushPage(context, builder()), child: const Text('a')),
''',
      extra: r'''
class Nav {
  static void pushPage(BuildContext c, Widget w) {
    Navigator.of(c).push(MaterialPageRoute(builder: (_) => w));
  }
}
''',
    );

    expect(
      listOf(map, 'unres').map((u) => u['x']),
      contains(startsWith('pushPage(')),
    );
  });
}
