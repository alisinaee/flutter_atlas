import 'package:test/test.dart';

import 'map_fixture.dart';

const _screens = '''
class HomeScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GetBuilder<FlowController>(
        init: FlowController(),
        builder: (controller) =>
            TextButton(onPressed: controller.next, child: Text('Next')),
      );
}

class AmountScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Text('a');
}

class CodeScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Text('c');
}

class DoneScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Text('d');
}
''';

const _app = '''
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'screens.dart';
import 'flow.dart';

void main() => runApp(GetMaterialApp(home: HomeScreen()));
''';

Map<String, Object?> _build(String flow) => mapOfProject({
      'lib/main.dart': _app,
      'lib/screens.dart': '''
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'flow.dart';
$_screens''',
      'lib/flow.dart': '''
import 'package:get/get.dart';
import 'screens.dart';
$flow''',
    });

List<String> _opens(Map<String, Object?> map) {
  final hub = (map['hubs']! as List).single as Map;
  return [for (final o in hub['opens'] as List) '${o['case']}:${o['b']}'];
}

void main() {
  test('a switch on a server value is one hub, in case order', () {
    final map = _build('''
class FlowController extends GetxController {
  String state = '';
  void next() {
    switch (state) {
      case 'AskAmount':
        Get.off(() => AmountScreen());
        break;
      case 'AskCode':
        _askCode();
        break;
      case 'Done':
        Get.offAll(() => DoneScreen());
        break;
    }
  }

  void _askCode() => Get.to(() => CodeScreen());
}
''');
    expect(_opens(map), [
      'AskAmount:AmountScreen',
      'AskCode:CodeScreen',
      'Done:DoneScreen',
    ]);
    final hub = (map['hubs']! as List).single as Map;
    expect(hub['n'], 'FlowController.next');
    expect(hub['on'], 'state');
    expect(hub['from'], ['HomeScreen']);
    expect(
      [
        for (final key in ['ext', 'edges'])
          for (final e in map[key] as List? ?? []) (e as Map)['b'],
      ],
      isNot(contains('AmountScreen')),
    );
  });

  test('an if chain on a menu item id is a hub', () {
    final map = _build('''
class FlowController extends GetxController {
  Item item = Item();
  void next() {
    if (item.id == 1) {
      Get.to(() => AmountScreen());
    } else if (item.id == 2 || item.id == 3) {
      Get.to(() => CodeScreen());
    }
    if (item.id == 4) Get.to(() => DoneScreen());
  }
}

class Item {
  int id = 0;
}
''');
    expect(_opens(map), ['1:AmountScreen', '2 | 3:CodeScreen', '4:DoneScreen']);
  });

  test('a map from a value to a page is a hub', () {
    final map = _build('''
final pages = {
  'amount': () => AmountScreen(),
  'code': () => CodeScreen(),
  'done': () => DoneScreen(),
};

class FlowController extends GetxController {
  String step = '';
  void next() => Get.to(pages[step]!);
}
''');
    expect(_opens(map), [
      'amount:AmountScreen',
      'code:CodeScreen',
      'done:DoneScreen',
    ]);
  });

  test('two outcomes that both end in the router are not a hub', () {
    final map = _build('''
class FlowController extends GetxController {
  String state = '';
  String result = '';
  void done() {
    switch (result) {
      case 'ok':
        next();
        break;
      case 'retry':
        next();
        break;
    }
  }

  void next() {
    switch (state) {
      case 'a':
        Get.to(() => AmountScreen());
        break;
      case 'b':
        Get.to(() => CodeScreen());
        break;
      case 'c':
        Get.to(() => DoneScreen());
        break;
    }
  }
}
''');
    expect((map['hubs']! as List).map((h) => (h as Map)['n']),
        ['FlowController.next']);
  });

  test('two branches are not a hub', () {
    final map = _build('''
class FlowController extends GetxController {
  bool ok = false;
  String state = '';
  void next() {
    if (state == 'a') Get.to(() => AmountScreen());
    if (state == 'b') Get.to(() => CodeScreen());
    Get.to(() => DoneScreen());
  }
}
''');
    expect(map['hubs'], isNull);
  });
}
