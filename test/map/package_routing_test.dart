import 'package:test/test.dart';

import 'map_fixture.dart';

String _screen(String name) =>
    '''
class $name extends StatelessWidget {
  const $name({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold();
}
''';

final _screens = [
  "import 'package:flutter/material.dart';",
  for (final name in ['HomeScreen', 'BooksScreen', 'BookScreen', 'AboutScreen'])
    _screen(name),
].join('\n');

/// Links as `From>To file:line`.
List<String> _edges(Map<String, Object?> map) => [
  for (final e in listOf(map, 'edges'))
    '${e['a']}>${e['b']} ${e['f']}:${e['l']}',
]..sort();

List<String> _unresolved(Map<String, Object?> map) =>
    [for (final u in listOf(map, 'unres')) '${u['f']}:${u['l']}']..sort();

Map<String, String> _routes(Map<String, Object?> map) => {
  for (final s in listOf(map, 'screens'))
    s['id']! as String: s['route']! as String,
};

Map<String, Object?> _app(String router, String home) => mapOfProject({
  'pubspec.yaml': 'name: demo\n',
  'lib/screens.dart': _screens,
  'lib/router.dart': router,
  'lib/home.dart': home,
});

String _home(String import, List<String> calls) =>
    '''
import 'package:flutter/material.dart';
$import

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key, required this.path});
  final String path;
  void go(BuildContext context, String id) {
${calls.map((c) => '    $c').join('\n')}
  }
  @override
  Widget build(BuildContext context) =>
      TextButton(onPressed: () => go(context, path), child: const Text('go'));
}

void main() => runApp(const MaterialApp(home: MenuScreen(path: '')));
''';

void main() {
  const beamer = "import 'package:beamer/beamer.dart';";

  test('Beamer route maps, path parameters and calls', () {
    final map = _app(
      '''
$beamer
import 'screens.dart';

final delegate = BeamerDelegate(
  locationBuilder: RoutesLocationBuilder(
    routes: {
      '/': (context, state, data) => const HomeScreen(),
      '/books': (context, state, data) => const BooksScreen(),
      '/books/:bookId': (context, state, data) =>
          const BeamPage(child: BookScreen()),
    },
  ),
);
''',
      _home(beamer, [
        r"Beamer.of(context).beamToNamed('/books/$id');",
        "context.beamToNamed('/books');",
        "context.beamToReplacementNamed('/nowhere');",
        'context.beamTo(SomeLocation());',
      ]),
    );
    expect(_edges(map), [
      'MenuScreen>BookScreen lib/home.dart:8',
      'MenuScreen>BooksScreen lib/home.dart:9',
    ]);
    expect(_unresolved(map), ['lib/home.dart:10', 'lib/home.dart:11']);
    expect(_routes(map)['BookScreen'], '/books/:bookId');
  });

  test('BeamLocation pages take the path that puts them on top', () {
    final map = _app(
      '''
$beamer
import 'screens.dart';

class BooksLocation extends BeamLocation<BeamState> {
  @override
  List<Pattern> get pathPatterns => ['/books/:bookId'];

  @override
  List<BeamPage> buildPages(BuildContext context, BeamState state) => [
        const BeamPage(child: HomeScreen()),
        if (state.uri.pathSegments.contains('books'))
          const BeamPage(child: BooksScreen()),
        if (state.pathParameters.containsKey('bookId'))
          const BeamPage(child: BookScreen()),
      ];
}

class AboutLocation extends BeamLocation<BeamState> {
  @override
  List<Pattern> get pathPatterns => ['/about'];

  @override
  List<BeamPage> buildPages(BuildContext context, BeamState state) => [
        const BeamPage(child: HomeScreen()),
        if (signedIn) const BeamPage(child: AboutScreen()),
      ];
}
''',
      _home(beamer, [
        "context.beamToNamed('/books/7');",
        "context.beamToNamed('/about');",
      ]),
    );
    expect(_edges(map), ['MenuScreen>BookScreen lib/home.dart:8']);
    // Which page `/about` shows depends on a test that cannot be read.
    expect(_unresolved(map), ['lib/home.dart:9']);
  });

  test('Routemaster maps, redirects and relative paths', () {
    const package = "import 'package:routemaster/routemaster.dart';";
    final map = _app(
      '''
$package
import 'screens.dart';

const bookPath = '/book/:id';
final routes = RouteMap(
  routes: {
    '/': (route) => const MaterialPage(child: HomeScreen()),
    bookPath: (route) => const MaterialPage(child: BookScreen()),
    '/about': (_) => const MaterialPage(child: AboutScreen()),
    '/old': (_) => const Redirect('/about'),
  },
);
''',
      _home(package, [
        r"Routemaster.of(context).push('/book/$id');",
        "final router = Routemaster.of(context);",
        "router.replace('/old');",
        "Routemaster.of(context).push('details');",
        'Routemaster.of(context).push(path);',
      ]),
    );
    expect(_edges(map), [
      'MenuScreen>AboutScreen lib/home.dart:10',
      'MenuScreen>BookScreen lib/home.dart:8',
    ]);
    expect(_unresolved(map), ['lib/home.dart:11', 'lib/home.dart:12']);
    expect(_routes(map)['BookScreen'], '/book/:id');
  });

  test('Qlevar nested routes, names and calls', () {
    const package = "import 'package:qlevar_router/qlevar_router.dart';";
    final map = _app(
      '''
$package
import 'screens.dart';

class AppRoutes {
  static final book = QRoute(
    path: r'/:id(^[0-9]+\$)',
    name: 'book',
    builder: () => const BookScreen(),
  );

  final routes = <QRoute>[
    QRoute(path: '/', builder: () => const HomeScreen()),
    QRoute(
      path: '/books',
      builder: () => const BooksScreen(),
      children: [book],
    ),
    QRoute.withChild(
      path: '/about',
      builderChild: (child) => const AboutScreen(),
    ),
  ];
}
''',
      _home(package, [
        r"QR.to('/books/$id');",
        "QR.toName('book', params: {'id': id});",
        "QR.navigator.replaceAll('/about');",
        'QR.to(path);',
        "QR.to('/missing');",
      ]),
    );
    expect(_edges(map), [
      'MenuScreen>AboutScreen lib/home.dart:10',
      'MenuScreen>BookScreen lib/home.dart:8',
      'MenuScreen>BookScreen lib/home.dart:9',
    ]);
    expect(_unresolved(map), ['lib/home.dart:11', 'lib/home.dart:12']);
    expect(_routes(map)['BookScreen'], '/books/:id');
  });

  test('the same names without the package imports mean nothing', () {
    final map = _app(
      '''
import 'screens.dart';

final a = RoutesLocationBuilder(routes: {'/x': (c, s, d) => const BookScreen()});
final b = RouteMap(routes: {'/y': (r) => const BooksScreen()});
final c = [QRoute(path: '/z', builder: () => const AboutScreen())];
''',
      _home('', [
        "context.beamToNamed('/x');",
        "Routemaster.of(context).push('/y');",
        "QR.to('/z');",
      ]),
    );
    expect(_edges(map), isEmpty);
    expect(_unresolved(map), isEmpty);
    // `routes:` maps of strings are read for any app, so /y is still a screen.
    expect(_routes(map).keys, ['BooksScreen', 'MenuScreen']);
  });
}
