import 'package:test/test.dart';

import 'map_fixture.dart';

const _shop = '''
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class CartController extends GetxController {
  final PageController pages = PageController();

  void review() => Pager.forward(pages);

  Future<void> pay(bool ok) async {
    if (ok) pages.animateToPage(2);
    await Get.to(() => DoneScreen());
  }

  void again() => Pager.show(controller: pages, page: 0);
}

class Pager {
  static void forward(PageController controller) => controller.nextPage();
  static void show({required PageController controller, required int page}) =>
      controller.jumpToPage(page);
}

class BigButton extends StatelessWidget {
  const BigButton({required this.title, required this.callback});
  final String title;
  final VoidCallback callback;
  @override
  Widget build(BuildContext context) =>
      TextButton(onPressed: callback, child: Text(title));
}

class CartScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) => GetBuilder<CartController>(
        init: CartController(),
        builder: (controller) => PageView(
          controller: controller.pages,
          children: [ItemsPage(), PaymentPage(), ReceiptPage()],
        ),
      );
}

class ItemsPage extends GetView<CartController> {
  @override
  Widget build(BuildContext context) =>
      BigButton(title: 'Review', callback: controller.review);
}

class PaymentPage extends GetView<CartController> {
  void _submit() => controller.pay(true);

  @override
  Widget build(BuildContext context) =>
      BigButton(title: 'Pay now', callback: () => _submit());
}

class ReceiptPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => Get.find<CartController>().again(),
        child: Text('Start over'),
      );
}

class DoneScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Text('done');
}

void main() => runApp(GetMaterialApp(home: CartScreen()));
''';

void main() {
  final map = mapOfProject({'lib/main.dart': _shop});

  test('navigation in a controller starts at its screen', () {
    final edge = listOf(map, 'edges').single;
    expect(edge['a'], 'CartScreen');
    expect(edge['b'], 'DoneScreen');
    expect(edge['via'], 'CartController.pay');
    expect(edge['on'], 'BigButton.callback');
    expect(edge['txt'], 'Pay now');
  });

  test('every tap is a trigger with its text', () {
    final triggers = {
      for (final t in listOf(map, 'trig')) '${t['m']}': '${t['txt']}',
    };
    expect(triggers, {
      'review': 'Review',
      'pay': 'Pay now',
      'again': 'Start over',
    });
  });

  test('pages of a screen and the moves between them', () {
    final screen = listOf(
      map,
      'screens',
    ).firstWhere((s) => s['id'] == 'CartScreen');
    expect(
      [for (final s in listOf(screen, 'steps')) '${s['i']}:${s['n']}'],
      ['0:ItemsPage', '1:PaymentPage', '2:ReceiptPage'],
    );
    expect(
      {
        for (final e in listOf(screen, 'stepEdges'))
          '${e['from']}>${e['to']} ${e['m']}',
      },
      {
        '0>1 CartController.review',
        '1>2 CartController.pay',
        '2>0 CartController.again',
      },
    );
  });
}
