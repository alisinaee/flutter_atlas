import 'package:test/test.dart';

import 'map_fixture.dart';

String _page(String name, [String body = "Scaffold(body: Text('x'))"]) =>
    '''
class $name extends StatelessWidget {
  const $name();
  @override
  Widget build(BuildContext context) => $body;
}
''';

const _head = "import 'package:flutter/material.dart';\n";

List<Map<Object?, Object?>> _nav(Map<String, Object?> map) => [
  for (final key in ['edges', 'ext'])
    for (final e in map[key] as List? ?? []) e as Map,
];

List<String> _targets(Map<String, Object?> map, String from) => [
  for (final e in _nav(map))
    if (e['a'] == from) '${e['b']}',
]..sort();

List<Object?> _unresolved(Map<String, Object?> map) => [
  for (final u in map['unres'] as List? ?? []) (u as Map)['l'],
];

String _button(String code) =>
    "TextButton(onPressed: () { $code; }, child: Text('b'))";

void main() {
  test('a route name is followed into the function that switches on it', () {
    String go(String to) => _button('Navigator.pushNamed(context, $to)');
    final map = mapOfProject({
      'lib/main.dart':
          '''$_head
class Paths {
  static const list = '/list';
  static const edit = '/edit';
  static const help = '/help';
  static const user = '/user/';
  static const gone = '/gone';
}

final router = PathRouter();
Object? session;

void main() => runApp(MaterialApp(
      home: Home(),
      onGenerateRoute: (rs) {
        if (session == null) {
          return MaterialPageRoute(builder: (_) => const ErrorPage());
        }
        var r = router.generateRoute(rs, 1);
        return r;
      },
    ));

class PathRouter {
  Route<dynamic> generateRoute(RouteSettings rs, int repo) {
    var route = rs.name ?? "";
    if (route == Paths.list ||
        route == Paths.edit ||
        route.startsWith(Paths.user)) {
      return PageRouteBuilder(
        settings: rs,
        pageBuilder: (_, _, _) => screenForRoute(route, repo)!,
      );
    }
    return MaterialPageRoute(
      settings: rs,
      builder: (context) => screenForRoute(route, repo)!,
    );
  }

  Widget? screenForRoute(String route, int repo) {
    if (route.startsWith(Paths.user)) return UserPage();
    switch (route) {
      case Paths.list:
        return ListPage();
      case Paths.edit:
        return EditPage();
      case Paths.help:
        return HelpPage();
    }
    return null;
  }
}
${_page('Home', "Column(children: [\n${go('Paths.list')},\n${go('Paths.edit')},\n${go('Paths.help')},\n${go("Paths.user + '7'")},\n${go('Paths.gone')},\n])")}
${_page('ErrorPage')}${_page('ListPage')}${_page('EditPage')}${_page('HelpPage')}${_page('UserPage')}''',
    });
    expect(_targets(map, 'Home'), [
      'EditPage',
      'HelpPage',
      'ListPage',
      'UserPage',
    ]);
    expect(_unresolved(map), hasLength(1));
  });

  test('a name that picks among pages with no condition links none', () {
    final map = mapOfProject({
      'lib/main.dart':
          '''$_head
void main() => runApp(MaterialApp(home: Home(), onGenerateRoute: generate));

Route<dynamic> generate(RouteSettings settings) {
  if (settings.name == '/a') {
    return MaterialPageRoute(builder: (_) => pageFor(settings.name!));
  }
  return MaterialPageRoute(builder: (_) => Home());
}

Widget pageFor(String name) => pages[name]!;

final pages = {'x': OnePage(), 'y': TwoPage()};
${_page('Home', _button("Navigator.pushNamed(context, '/a')"))}
${_page('OnePage')}${_page('TwoPage')}''',
    });
    expect(_targets(map, 'Home'), isEmpty);
    expect(_unresolved(map), isNotEmpty);
  });

  test('a delegate compares with a method inside a builder closure', () {
    final map = mapOfProject({
      'lib/main.dart':
          '''$_head
void main() => runApp(MaterialApp.router(routerDelegate: MyRouter.instance));

class Routes<T> {
  const Routes._(this.path);
  final String path;
  static const home = Routes._('/');
  static const settings = Routes._('/settings');
  static final artist = Routes._('/artist');
  Routes<T> withArguments(Object a) => this;
  bool hasSameLocation(Routes<T> other) => path == other.path;
}

class FadePage extends Page<void> {
  FadePage({required this.child, super.key});
  final Widget child;
  @override
  Route<void> createRoute(BuildContext context) =>
      PageRouteBuilder(pageBuilder: (_, _, _) => child);
}

class Wrap extends StatelessWidget {
  Wrap({required this.builder});
  final WidgetBuilder builder;
  @override
  Widget build(BuildContext context) => builder(context);
}

class MyDelegate<T> extends RouterDelegate<T> with ChangeNotifier {
  final List<Routes> stack = [Routes.home];
  void goto(Routes route) => stack.add(route);

  @override
  Widget build(BuildContext context) => Wrap(builder: (context) {
        final pages = <Page<void>>[];
        for (final route in stack) {
          if (route.hasSameLocation(Routes.settings)) {
            pages.add(FadePage(child: const SettingsPage()));
          } else if (route.hasSameLocation(Routes.artist)) {
            pages.add(FadePage(child: const ArtistPage()));
          } else if (route.hasSameLocation(Routes.home)) {
            pages.add(FadePage(child: const HomePage()));
          }
        }
        return Navigator(pages: pages);
      });
}

class MyRouter {
  static final instance = MyDelegate<Object>();
}

${_page('HomePage', "Column(children: [\n${_button('MyRouter.instance.goto(Routes.settings)')},\n${_button('MyRouter.instance.goto(Routes.artist.withArguments(1))')},\n])")}
${_page('SettingsPage')}${_page('ArtistPage')}''',
    });
    expect(_targets(map, 'HomePage'), ['ArtistPage', 'SettingsPage']);
  });

  test('a store connector page builder stands for its page', () {
    final map = mapOfProject({
      'lib/main.dart': '''$_head
import 'package:flutter_redux/flutter_redux.dart';

void main() => runApp(MaterialApp(home: Home(), routes: {
      ItemScreen.route: (_) => ItemScreenBuilder(),
    }));

class ItemScreenBuilder extends StatelessWidget {
  @override
  Widget build(BuildContext context) => StoreConnector<int, int>(
        converter: (store) => 1,
        builder: (context, vm) => ItemScreen(viewModel: vm),
      );
}

class ItemScreen extends StatelessWidget {
  static const route = '/item';
  ItemScreen({required this.viewModel});
  final int viewModel;
  @override
  Widget build(BuildContext context) => Scaffold();
}
${_page('Home', _button('Navigator.pushNamed(context, ItemScreen.route)'))}''',
    });
    expect(_targets(map, 'Home'), ['ItemScreen']);
    expect(
      {for (final s in listOf(map, 'screens')) s['id']},
      {'Home', 'ItemScreen'},
    );
  });

  test('a navigation reached with an unknown target is listed where it is', () {
    final map = mapOfProject({
      'lib/main.dart': '''$_head
import 'package:redux/redux.dart';

final navigatorKey = GlobalKey<NavigatorState>();

void main() => runApp(MaterialApp(home: Home()));

class Open {
  Open(this.target);
  final String target;
}

List<Middleware<int>> middleware() => [TypedMiddleware<int, Open>(_open())];

Middleware<int> _open() => (store, action, next) {
      navigatorKey.currentState!.pushNamed(action.target); // open
    };

void show(String where) {
  navigatorKey.currentState!.pushNamed(where); // show
}
${_page('Home', "Column(children: [\n${_button('store.dispatch(Open(Uri.base.path))')},\n${_button('show(Uri.base.path)')},\n])")}''',
    });
    final source = [
      for (final u in map['unres'] as List? ?? []) '${(u as Map)['x']}',
    ];
    expect(source.join(' '), contains('pushNamed'));
    expect(_unresolved(map), hasLength(greaterThanOrEqualTo(2)));
  });
}
