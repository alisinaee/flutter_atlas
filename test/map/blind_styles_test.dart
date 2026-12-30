import 'package:test/test.dart';

import 'map_fixture.dart';

String _page(String name, [String body = "Scaffold(body: Text('x'))"]) =>
    '''
class $name extends StatelessWidget {
  static const route = '/$name';
  const $name();
  @override
  Widget build(BuildContext context) => $body;
}
''';

const _head = "import 'package:flutter/material.dart';\n";

List<String> _edges(Map<String, Object?> map) => [
  for (final key in ['edges', 'ext'])
    for (final e in map[key] as List? ?? [])
      '${(e as Map)['a'] ?? '-'}>${e['b']} ${e['l']}',
];

Set<Object?> _screens(Map<String, Object?> map) => {
  for (final s in listOf(map, 'screens')) s['id'],
};

List<Object?> _unresolved(Map<String, Object?> map) => [
  for (final u in map['unres'] as List? ?? []) (u as Map)['l'],
];

void main() {
  test('static route names in a map built elsewhere', () {
    final map = mapOfProject({
      'lib/main.dart':
          '''$_head
final bool beta = false;

class App extends StatelessWidget {
  Map<String, WidgetBuilder> _routes() {
    final routes = <String, WidgetBuilder>{
      Home.route: (_) => Home(),
      if (beta) Lab.route: (_) => Lab(),
    };
    routes[Extra.route] = (_) => Extra();
    routes.addAll({More.route: (_) => More()});
    return routes;
  }

  @override
  Widget build(BuildContext context) {
    final table = beta ? _routes() : {..._routes()};
    return MaterialApp(initialRoute: Home.route, routes: table);
  }
}
${_page('Home', "TextButton(onPressed: () => Navigator.pushNamed(context, More.route), child: Text('m'))")}
${_page('Lab')}${_page('Extra')}${_page('More')}''',
    });
    expect(_screens(map), containsAll(['Home', 'Lab', 'Extra', 'More']));
    expect(_edges(map), contains(startsWith('Home>More')));
  });

  test('a redux middleware navigates for the page that dispatches', () {
    final map = mapOfProject({
      'lib/main.dart':
          '''$_head
import 'package:redux/redux.dart';

final navigatorKey = GlobalKey<NavigatorState>();

void main() => runApp(MaterialApp(
      navigatorKey: navigatorKey,
      home: Home(),
      routes: {Editor.route: (_) => Editor()},
    ));

class EditItem {}

List<Middleware<int>> middleware() =>
    [TypedMiddleware<int, EditItem>(_edit())];

Middleware<int> _edit() => (store, action, next) {
      next(action);
      navigatorKey.currentState!.pushNamed(Editor.route);
    };
${_page('Home', "TextButton(onPressed: () => store.dispatch(EditItem()), child: Text('e'))")}
${_page('Editor')}''',
    });
    final edge = listOf(map, 'edges').single;
    expect('${edge['a']}>${edge['b']}', 'Home>Editor');
    expect(edge['via'], '_edit');
  });

  test('a router object switches on the settings name', () {
    final map = mapOfProject({
      'lib/main.dart':
          '''$_head
final router = AppRouter();
bool signedIn = false;

void main() =>
    runApp(MaterialApp(onGenerateRoute: (s) => router.generate(s)));

class AppRouter {
  Route<dynamic> generate(RouteSettings settings) {
    final name = settings.name ?? '';
    if (name.startsWith('/item/')) return _wrap(Item(), settings);
    switch (name) {
      case '/':
        return _wrap(signedIn ? Home() : Login(), settings);
      case '/about':
        return _wrap(About(), settings);
      default:
        return _wrap(Missing(), settings);
    }
  }

  Route<dynamic> _wrap(Widget child, RouteSettings settings) =>
      MaterialPageRoute(builder: (_) => child, settings: settings);
}
${_page('Home', "TextButton(onPressed: () => Navigator.pushNamed(context, '/about'), child: Text('a'))")}
${_page('Login')}${_page('About')}${_page('Item')}${_page('Missing')}''',
    });
    expect(
      _screens(map),
      containsAll(['Home', 'Login', 'About', 'Item', 'Missing']),
    );
    expect(_edges(map), contains(startsWith('Home>About')));
  });

  test('a router delegate builds pages from constants on its stack', () {
    final map = mapOfProject({
      'lib/main.dart':
          '''$_head
final router = Delegate();

void main() => runApp(MaterialApp.router(routerDelegate: router));

class AppPath {
  const AppPath(this.name);
  final String name;
}

class AppRoutes {
  static const home = AppPath('home');
  static const settings = AppPath('settings');
}

class Delegate extends RouterDelegate<AppPath> with ChangeNotifier {
  final List<AppPath> stack = [AppRoutes.home];

  void goto(AppPath path) {
    stack.add(path);
    notifyListeners();
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Page<dynamic>>[];
    for (final path in stack) {
      if (path == AppRoutes.home) {
        pages.add(MaterialPage(child: HomeRoute()));
      } else if (path == AppRoutes.settings) {
        pages.add(MaterialPage(child: SettingsRoute()));
      }
    }
    return Navigator(pages: pages, onPopPage: (r, v) => r.didPop(v));
  }
}
${_page('HomeRoute', "TextButton(onPressed: () => router.goto(AppRoutes.settings), child: Text('s'))")}
${_page('SettingsRoute')}''',
    });
    expect(_screens(map), containsAll(['HomeRoute', 'SettingsRoute']));
    expect(_edges(map), contains(startsWith('HomeRoute>SettingsRoute')));
  });

  test('a loader opened as a route stands for the page it builds', () {
    final map = mapOfProject({
      'lib/main.dart':
          '''$_head
void main() => runApp(MaterialApp(home: Home()));

Future<int> load() async => 1;

class Loader extends StatelessWidget {
  @override
  Widget build(BuildContext context) => FutureBuilder<int>(
        future: load(),
        builder: (context, snapshot) =>
            snapshot.hasData ? Detail() : CircularProgressIndicator(),
      );
}

class Rows extends StatelessWidget {
  @override
  Widget build(BuildContext context) => FutureBuilder<int>(
        future: load(),
        builder: (context, snapshot) => ListView(),
      );
}
${_page('Home', "Column(children: [TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Loader())), child: Text('d')),\nTextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => Rows())), child: Text('r'))])")}
${_page('Detail')}''',
    });
    expect(_screens(map), {'Home', 'Detail'});
    expect(_edges(map), contains(startsWith('Home>Detail')));
    expect(_unresolved(map), isNotEmpty);
  });

  for (final (style, helper, use) in [
    (
      'method',
      '''
  Widget item(BuildContext context, String route) => ListTile(
        onTap: () => Navigator.pushNamed(context, route),
      );''',
      (String r) => 'item(context, $r)',
    ),
    ('widget', '', (String r) => 'Item(target: $r)'),
    ('stateful widget', '', (String r) => 'Entry(target: $r)'),
    ('function', '', (String r) => 'entry(context, title: "t", target: $r)'),
    (
      'guarded method',
      '''
  Widget item(BuildContext context, String route) => ListTile(
        onTap: () {
          Navigator.of(context).pop();
          if (ModalRoute.of(context)?.settings.name != route) {
            Navigator.of(context).pushReplacementNamed(route);
          }
        },
      );''',
      (String r) => 'item(context, $r)',
    ),
  ]) {
    test('a menu helper of style $style names each target at its line', () {
      final map = mapOfProject({
        'lib/main.dart':
            '''$_head
void main() => runApp(MaterialApp(home: Menu(), routes: {
      One.route: (_) => One(),
      Two.route: (_) => Two(),
    }));

class Item extends StatelessWidget {
  Item({required this.target});
  final String target;
  @override
  Widget build(BuildContext context) =>
      ListTile(onTap: () => Navigator.pushNamed(context, target));
}

Widget entry(BuildContext context,
        {required String title, required String target}) =>
    ListTile(onTap: () => Navigator.pushNamed(context, target));

class Entry extends StatefulWidget {
  Entry({required this.target});
  final String target;
  @override
  State<Entry> createState() => _EntryState();
}

class _EntryState extends State<Entry> {
  void _open() {
    Navigator.pushNamed(context, widget.target);
  }

  @override
  Widget build(BuildContext context) => ListTile(onTap: _open);
}

class Menu extends StatelessWidget {
$helper
  @override
  Widget build(BuildContext context) => Drawer(
        child: ListView(children: [
          ${use('One.route')},
          ${use('Two.route')},
        ]),
      );
}
${_page('One')}${_page('Two')}''',
      });
      final lines = {
        for (final e in _edges(map))
          if (e.startsWith('Menu>')) e,
      };
      expect(lines.length, 2);
      expect(lines.map((e) => e.split(' ')[1]).toSet().length, 2);
    });
  }

  test('a project router call with an unknown target is listed', () {
    final map = mapOfProject({
      'lib/main.dart': '''$_head
void main() => runApp(MaterialApp(home: Home()));

class AppRouter {
  void goto(Object where) => print(where);
}

final router = AppRouter();
${_page('Home', "TextButton(onPressed: () => router.goto(Uri.base), child: Text('g'))")}''',
    });
    expect(_unresolved(map), isNotEmpty);
  });

  test('preference objects and a preferences wrapper list their keys', () {
    final map = mapOfProject({
      'lib/main.dart': '''$_head
import 'package:shared_preferences/shared_preferences.dart';

late SharedPreferences prefs;

class Pref<T> {
  Pref(this.key, this.fallback);
  final String key;
  final T fallback;
  T get() => prefs.get(key) as T? ?? fallback;
  void set(T value) => prefs.setString(key, '\$value');
}

class Settings {
  static final sort = Pref<String>('sort_order', 'a');
  static final theme = Pref<String>('theme', 'b');
}

class Storage {
  Storage(this.inner);
  final SharedPreferences inner;
  String? read(String name) => inner.getString(name);
}

void main() {
  Settings.sort.get();
  Settings.theme.set('x');
  Storage(prefs).read('token');
  runApp(MaterialApp());
}
''',
    });
    final found = {for (final s in listOf(map, 'store')) '${s['k']} ${s['l']}'};
    expect(found.map((e) => e.split(' ').first).toSet(), {
      'sort_order',
      'theme',
      'token',
    });
  });

  test('preference subclasses and instance fields list their keys', () {
    final map = mapOfProject({
      'lib/main.dart': '''$_head
import 'package:shared_preferences/shared_preferences.dart';

late SharedPreferences prefs;

abstract class Pref<T> {
  Pref({required this.key, required this.fallback});
  final String key;
  final T fallback;
  T get value => read(key) ?? fallback;
  T? read(String key);
  Future<void> setValue(T value);
}

class BoolPref extends Pref<bool> {
  BoolPref({required super.key, required super.fallback});
  @override
  bool? read(String key) => prefs.getBool(key);
  @override
  Future<void> setValue(bool value) => prefs.setBool(key, value);
}

class Preferences {
  final dark = BoolPref(key: 'dark_mode', fallback: false);
  final sound = BoolPref(key: 'sound_on', fallback: true);
}

void main() {
  final preferences = Preferences();
  print(preferences.dark.value);
  preferences.sound.setValue(false);
  runApp(MaterialApp());
}
''',
    });
    expect({
      for (final s in listOf(map, 'store')) s['k'],
    }, containsAll(['dark_mode', 'sound_on']));
  });

  test('a message helper is one entry, its callers in by', () {
    final map = mapOfProject({
      'lib/main.dart': '''$_head
void showToast(String text) => Fluttertoast.showToast(msg: text);

class Messages {
  static void showErrorSnackBar(BuildContext context, String text) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(text)));
}

void main() => runApp(MaterialApp(home: Home()));
${_page('Home', "Column(children: [TextButton(onPressed: () => showToast('a'), child: Text('a')), TextButton(onPressed: () => Messages.showErrorSnackBar(context, 'b'), child: Text('b'))])")}''',
    });
    final overlays = listOf(map, 'ovl');
    expect(overlays.length, 2);
    expect([for (final o in overlays) (o['by'] as List).length], [1, 1]);
  });

  test('a text controller is no state holder, generated files are skipped', () {
    final map = mapOfProject({
      'lib/generated/client.dart': '''
import 'package:dio/dio.dart';

Future<void> generated(Dio dio) => dio.get('/generated');
''',
      'lib/main.dart': '''$_head
import 'generated/client.dart';

class MoneyController extends TextEditingController {}

void main() => runApp(MaterialApp());
''',
    });
    expect(map['logic'], isNull);
    expect(map['api'], isNull);
  });
}
