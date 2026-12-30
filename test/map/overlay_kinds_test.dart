import 'package:test/test.dart';

import 'map_fixture.dart';

void main() {
  test('menus, sheets, pickers, about boxes and bars are all found', () {
    final map = mapOfProject({
      'lib/main.dart': '''
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

void main() => runApp(MaterialApp(home: HomeScreen()));

class HomeScreen extends StatelessWidget {
  final key = GlobalKey<ScaffoldState>();

  void sheet(BuildContext context) => showCupertinoModalPopup(
        context: context,
        builder: (_) => CupertinoActionSheet(actions: const []),
      );

  void date(BuildContext context) => showCupertinoModalPopup(
        context: context,
        builder: (_) => CupertinoDatePicker(onDateTimeChanged: print),
      );

  void old() => key.currentState!.showSnackBar(SnackBar(content: Text('o')));

  void bar(BuildContext context) => Flushbar(message: 'f').show(context);

  void cascade(BuildContext context) {
    Flushbar(message: 'g')..show(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(children: [
          PopupMenuButton<int>(itemBuilder: (_) => []),
          MenuAnchor(menuChildren: const []),
          DropdownMenu<int>(dropdownMenuEntries: const []),
          DropdownButton<int>(items: const [], onChanged: (_) {}),
          TextButton(
            onPressed: () => showAboutDialog(context: context),
            child: Text('about'),
          ),
          AboutListTile(),
        ]),
      );
}
''',
    });

    expect(
      [for (final o in listOf(map, 'ovl')) '${o['l']} ${o['k']}']..sort(
        (a, b) =>
            int.parse(a.split(' ')[0]).compareTo(int.parse(b.split(' ')[0])),
      ),
      [
        '9 sheet',
        '14 picker',
        '19 message',
        '21 message',
        '24 message',
        '30 menu',
        '31 menu',
        '32 menu',
        '33 menu',
        '35 dialog',
        '38 dialog',
      ],
    );
  });
}
