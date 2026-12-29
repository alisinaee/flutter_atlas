import 'package:test/test.dart';

import 'map_fixture.dart';

List<int> _lines(Map<String, Object?> map) =>
    [for (final o in listOf(map, 'ovl')) o['l'] as int]..sort();

void main() {
  const head = '''
import 'package:flutter/material.dart';

void main() => runApp(MaterialApp(home: HomeScreen()));

class HomeScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          TextButton(onPressed: () => ask(context), child: Text('a')),
          TextButton(onPressed: () => ask(context), child: Text('b')),
        ]),
      );
}
''';

  test('a helper with fixed content is one dialog', () {
    final map = mapOfProject({
      'lib/main.dart': '''$head
void ask(BuildContext context) =>
    showDialog(context: context, builder: (_) => Text('sure?'));
''',
    });
    expect(_lines(map), [16]);
  });

  test('a helper that shows what it is given counts once per caller', () {
    final map = mapOfProject({
      'lib/main.dart': '''$head
void ask(BuildContext context, {Widget body = const Text('x')}) =>
    showDialog(context: context, builder: (_) => body);
''',
    });
    expect(_lines(map), [9, 10]);
  });
}
