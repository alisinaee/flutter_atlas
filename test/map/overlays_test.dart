import 'package:test/test.dart';

import 'map_fixture.dart';

void main() {
  test('dialogs and bottom sheets are listed with their owning widget', () {
    final map = mapOfProject({
      'pubspec.yaml': 'name: demo\n',
      'lib/main.dart': r'''
import 'package:flutter/material.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context) => Column(children: [
        TextButton(
          onPressed: () => showDialog(context: context, builder: (_) => const Text('Hi')),
          child: const Text('dialog'),
        ),
        TextButton(
          onPressed: () => showModalBottomSheet(context: context, builder: (_) => const Text('Sheet')),
          child: const Text('sheet'),
        ),
      ]);
}
''',
    });

    final overlays = listOf(map, 'ovl');
    expect(map['overlays'], 2);
    expect(
      overlays.map((o) => o['n']),
      unorderedEquals(['showDialog', 'showModalBottomSheet']),
    );
    expect(overlays.every((o) => o['w'] == 'HomeScreen'), isTrue);
    expect(overlays.firstWhere((o) => o['n'] == 'showDialog')['k'], 'dialog');
  });
}
