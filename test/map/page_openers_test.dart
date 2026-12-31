import 'package:test/test.dart';

import 'map_fixture.dart';

String _page(String name, [String extra = '']) =>
    '''
class $name extends StatelessWidget {
  const $name({super.key});
  $extra
  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('$name'));
}
''';

String _home(String button) =>
    '''
class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(body: $button);
}
void main() => runApp(MaterialApp(home: HomePage()));
''';

Map<String, Object?> _app(String source) => mapOfProject({
  'pubspec.yaml': 'name: demo\n',
  'lib/main.dart': "import 'package:flutter/material.dart';\n$source",
});

List<String> _links(Map<String, Object?> map) => [
  for (final e in listOf(map, 'edges')) '${e['a']}>${e['b']}',
];

void main() {
  test('a route object kept beside the page opens that page', () {
    final map = _app('''
${_page('DetailPage', 'static const route = AppRoute(page: DetailPage.new, path: "/d");')}
${_home('TextButton(onPressed: () => DetailPage.route.go(context), child: Text("d"))')}
''');
    expect(_links(map), ['HomePage>DetailPage']);
    expect(listOf(map, 'unres'), isEmpty);
  });

  test('a router with an error page is not a route object', () {
    final map = mapOfProject({
      'pubspec.yaml': 'name: demo\n',
      'lib/main.dart':
          '''
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
final appRouter = GoRouter(
  errorPageBuilder: (c, s) => MaterialPage(child: LostPage()),
  routes: [
    GoRoute(path: '/', builder: (c, s) => HomePage()),
    GoRoute(path: '/detail', builder: (c, s) => DetailPage()),
  ],
);
void main() => runApp(MaterialApp.router(routerConfig: appRouter));
${_page('LostPage')}${_page('DetailPage')}
class HomePage extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => appRouter.go('/detail'), child: Text('d'));
}
''',
    });
    expect(_links(map), ['HomePage>DetailPage']);
  });

  test('a page that opens itself through an extension is read where used', () {
    final map = _app('''
class AppNavigator {
  static final inst = AppNavigator();
  final key = GlobalKey<NavigatorState>();
  void navigateTo(Widget page) => _show(page);
  void _show(Widget page) {}
}
mixin RoutePage on Widget {}
extension RoutePageUtils on RoutePage {
  void navigate() => AppNavigator.inst.navigateTo(this);
}
class DetailPage extends StatelessWidget with RoutePage {
  @override
  Widget build(BuildContext context) => Scaffold(body: Text('d'));
}
${_home('TextButton(onPressed: () => DetailPage().navigate(), child: Text("d"))')}
''');
    expect(_links(map), ['HomePage>DetailPage']);
    expect(listOf(map, 'unres'), isEmpty);
  });

  test('a pop-up shown by the project navigator is a dialog, not a page', () {
    final map = _app('''
class AppNavigator {
  static final inst = AppNavigator();
  void navigateDialog({required Widget dialog}) {}
}
class AskBox extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Text('?');
}
${_home('TextButton(onPressed: () => AppNavigator.inst.navigateDialog(dialog: AskBox()), child: Text("d"))')}
''');
    expect(_links(map), isEmpty);
    expect(listOf(map, 'unres'), isEmpty);
    final dialog = listOf(map, 'ovl').single;
    expect(dialog['k'], 'dialog');
    expect(dialog['n'], 'navigateDialog');
  });

  test('other spellings of push count only when a page can be read', () {
    final map = _app('''
${_page('DetailPage')}
class Painter { void paint(PaintingContext context) => context.pushLayer(1, 2); }
${_home('TextButton(onPressed: () => context.pushRootImmediately(() => DetailPage()), child: Text("d"))')}
''');
    expect(_links(map), ['HomePage>DetailPage']);
    expect(listOf(map, 'unres'), isEmpty);
  });

  test('a frame around a page is not the page', () {
    final map = _app('''
class BackGuard extends StatelessWidget {
  const BackGuard({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => PopScope(child: child);
}
${_page('DetailPage')}
${_home('TextButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BackGuard(child: DetailPage()))), child: Text("d"))')}
''');
    expect(_links(map), ['HomePage>DetailPage']);
  });

  test('a link in a shared function lists the places that call it', () {
    final map = _app('''
${_page('DetailPage')}
void openDetail(BuildContext context) => Navigator.push(
  context, MaterialPageRoute(builder: (_) => DetailPage()));
class Stray { void run(BuildContext c) => openDetail(c); }
${_home('TextButton(onPressed: () => openDetail(context), child: Text("Details"))')}
''');
    final link = listOf(map, 'edges').single;
    expect(link['w'], 'openDetail');
    expect(link['txt'], 'Details');
    expect((link['by']! as List).single, containsPair('c', 'HomePage'));
    // A caller no screen contains is told as well.
    final outside = listOf(map, 'ext').singleWhere((e) => e['by'] != null);
    expect((outside['by']! as List).single, containsPair('c', 'Stray'));
  });

  test('pages chosen inside one push make a hub, and rows do not guess', () {
    final map = _app('''
${_page('APage')}${_page('BPage')}${_page('CPage')}
void openSetting(BuildContext context, String name) => Navigator.push(
  context,
  MaterialPageRoute(builder: (_) => switch (name) {
    'a' => APage(), 'b' => BPage(), _ => CPage(),
  }),
);
void onRow(BuildContext context, String row) {
  switch (row) {
    case 'first': openSetting(context, map(row));
    case 'second': openSetting(context, map(row));
    case 'third': openSetting(context, map(row));
  }
}
${_home('TextButton(onPressed: () => onRow(context, "first"), child: Text("d"))')}
''');
    final hub = listOf(map, 'hubs').single;
    expect(hub['n'], 'openSetting');
    expect(
      [for (final o in hub['opens']! as List) '${o['case']}:${o['b']}'],
      ['a:APage', 'b:BPage', '_:CPage'],
    );
    expect(listOf(map, 'unres'), hasLength(3));
  });
}
