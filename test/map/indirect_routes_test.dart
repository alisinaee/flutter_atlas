import 'package:test/test.dart';

import 'map_fixture.dart';

String _page(String name, [String annotation = '']) =>
    '''
$annotation
class $name extends StatelessWidget {
  const $name();
  @override
  Widget build(BuildContext context) => Scaffold(body: Text('x'));
}
''';

List<String> _edges(Map<String, Object?> map) => [
  for (final e in listOf(map, 'edges')) '${e['a']}>${e['b']} ${e['l']}',
];

void main() {
  test('a typed route kept in a local, with its generated class in lib', () {
    final map = mapOfProject({
      'lib/router.gr.dart': '''
part of 'main.dart';

class DetailsRoute extends PageRouteInfo<void> {
  const DetailsRoute();
}
''',
      'lib/main.dart': '''
import 'package:auto_route/auto_route.dart';
import 'package:flutter/material.dart';

part 'router.gr.dart';

void main() => runApp(MaterialApp(home: Home()));

class Home extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () {
          final route = DetailsRoute();
          context.router.push(route);
        },
        child: Text('go'),
      );
}
${_page('DetailsPage', '@RoutePage()')}''',
    });

    expect(_edges(map).single, startsWith('Home>DetailsPage'));
  });

  test('navigation run for a bloc event belongs to the tap that adds it', () {
    final map = mapOfProject({
      'lib/main.dart': '''
import 'package:fluro/fluro.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

void main() => runApp(MaterialApp(home: Home()));

class Navigation {
  final router = FluroRouter();
  final handler = Handler(handlerFunc: (context, params) => About());
  void define() => router.define('/about', handler: handler);
  void go(BuildContext context, String path) =>
      router.navigateTo(context, path);
}

class OpenAbout {}

class NavigationBloc extends Bloc<Object, int> {
  NavigationBloc(this.navigation, this.context) : super(0) {
    on<OpenAbout>((event, emit) => navigation.go(context, '/about'));
  }
  final Navigation navigation;
  final BuildContext context;
}

class Home extends StatelessWidget {
  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => context.read<NavigationBloc>().add(OpenAbout()),
        child: Text('about'),
      );
}
${_page('About')}''',
    });

    expect(_edges(map), contains('Home>About 28'));
  });
}
