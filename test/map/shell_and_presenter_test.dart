import 'package:test/test.dart';

import 'map_fixture.dart';

const _head = '''
import 'package:flutter/material.dart';
''';

String _page(String name) =>
    '''
class $name extends StatelessWidget {
  const $name();
  @override
  Widget build(BuildContext context) => Scaffold(body: Text('x'));
}
''';

Set<Object?> _screens(Map<String, Object?> map) => {
  for (final s in listOf(map, 'screens')) s['id'],
};

void main() {
  test('pages of a PageView with a navigation bar are tabs', () {
    final map = mapOfProject({
      'lib/main.dart': '''$_head
void main() => runApp(MaterialApp(home: Shell()));

class Shell extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scaffold(
        body: PageView(children: const [Feed(), Account()]),
        bottomNavigationBar: BottomNavigationBar(items: const []),
      );
}
${_page('Feed')}${_page('Account')}''',
    });
    expect(_screens(map), containsAll(['Shell', 'Feed', 'Account']));
  });

  test('a TabBar inside an inner page does not make app tabs', () {
    final map = mapOfProject({
      'lib/main.dart': '''$_head
void main() => runApp(MaterialApp(home: Home()));

class Home extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => Orders())),
        child: Text('o'),
      );
}

class Orders extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(bottom: TabBar(tabs: const [])),
        body: TabBarView(children: const [OpenView(), DoneView()]),
      );
}
${_page('OpenView')}${_page('DoneView')}''',
    });
    expect([
      for (final s in listOf(map, 'screens'))
        if (s['kind'] == 'tab') s['id'],
    ], isEmpty);
  });

  test('a page handed to the project\'s own sheet helper is opened', () {
    final map = mapOfProject({
      'lib/main.dart': '''$_head
void main() => runApp(MaterialApp(home: Home()));

Future<void> openSheet(BuildContext context, {required WidgetBuilder builder}) =>
    showModalBottomSheet(context: context, builder: (c) => builder(c));

class Home extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => openSheet(context, builder: (_) => Settings()),
        child: Text('s'),
      );
}
${_page('Settings')}''',
    });
    expect(
      [for (final e in listOf(map, 'edges')) '${e['a']}>${e['b']}'],
      ['Home>Settings'],
    );
  });

  test('a path added to the current one finds the route that ends so', () {
    final map = mapOfProject({
      'lib/main.dart': '''$_head
import 'package:go_router/go_router.dart';

final router = GoRouter(routes: [
  GoRoute(path: '/', builder: (c, s) => Home(), routes: [
    GoRoute(path: 'item/:id', builder: (c, s) => Item()),
    GoRoute(path: 'help', builder: (c, s) => Help()),
  ]),
]);

void main() => runApp(MaterialApp.router(routerConfig: router));

class Home extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => context.go('\${router.location}/item/1'),
        child: Text('s'),
      );
}
${_page('Item')}${_page('Help')}''',
    });
    expect(
      [for (final e in listOf(map, 'edges')) '${e['a']}>${e['b']}'],
      ['Home>Item'],
    );
  });
}
