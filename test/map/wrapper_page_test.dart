import 'package:test/test.dart';

import 'map_fixture.dart';

void main() {
  test('a widget that only provides a page is reported as that page', () {
    final map = mapOfProject({
      'lib/main.dart': '''
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

void main() => runApp(MaterialApp(home: HomeContainer()));

class HomeContainer extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => Model(),
        child: HomeScreen(),
      );
}

class Model extends ChangeNotifier {}

class HomeScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scaffold(body: Text('h'));
}
''',
    });
    final screens = [for (final s in listOf(map, 'screens')) s['id']];
    expect(screens, ['HomeScreen']);
  });

  test('a shared frame that is given its content is not the page', () {
    final map = mapOfProject({
      'lib/main.dart': '''
import 'package:flutter/material.dart';

void main() => runApp(MaterialApp(home: OrdersScreen()));

class OrdersScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) => FrameScreen(
        title: 'Orders',
        child: Text('o'),
      );
}

class FrameScreen extends StatelessWidget {
  const FrameScreen({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(body: child);
}
''',
    });
    final screens = [for (final s in listOf(map, 'screens')) s['id']];
    expect(screens, ['OrdersScreen']);
  });
}
