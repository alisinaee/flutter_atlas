import 'package:test/test.dart';

import 'map_fixture.dart';

void main() {
  test(
    'a message helper lists what each caller says, and so does the screen',
    () {
      final map = mapOfProject({
        'lib/main.dart': '''
import 'package:flutter/material.dart';

void main() => runApp(MaterialApp(home: HomeScreen()));

class Notify {
  static void error(BuildContext context, String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
}

class HomeScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          TextButton(
            onPressed: () => Notify.error(context, 'No network'),
            child: Text('a'),
          ),
          TextButton(
            onPressed: () => Notify.error(context, context.l10n.failed),
            child: Text('b'),
          ),
        ]),
      );
}
''',
      });

      final overlay = listOf(map, 'ovl').single;
      expect(overlay['l'], 7);
      expect(
        [
          for (final use in overlay['by'] as List)
            '${(use as Map)['c']} ${use['txt']}',
        ],
        ['HomeScreen No network', 'HomeScreen context.l10n.failed'],
      );
      final screen = listOf(map, 'screens').single;
      expect(
        [for (final m in screen['msg'] as List) (m as Map)['t']],
        ['No network', 'context.l10n.failed'],
      );
    },
  );
}
