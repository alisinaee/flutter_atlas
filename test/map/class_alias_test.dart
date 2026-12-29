import 'package:test/test.dart';

import 'map_fixture.dart';

void main() {
  for (final (how, lookup) in [
    ('get_it', 'GetIt.I<CartStore>()'),
    ('provider', 'context.read<CartStore>()'),
  ]) {
    test('a store published by an alias is one holder, found by $how', () {
      _check(lookup);
    });
  }
}

void _check(String lookup) {
  final map = mapOfProject({
    'lib/main.dart':
        '''
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:get_it/get_it.dart';
import 'cart_store.dart';

void main() => runApp(MaterialApp(home: CartScreen()));

class CartScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final store = $lookup;
    return Scaffold(
      body: Observer(
        builder: (_) => TextButton(
          onPressed: () => store.pay(),
          child: Text('Pay \${store.total}'),
        ),
      ),
    );
  }
}
''',
    'lib/cart_store.dart': '''
import 'package:dio/dio.dart';
import 'package:mobx/mobx.dart';

part 'cart_store.g.dart';

class CartStore = _CartStore with _\$CartStore;

abstract class _CartStore with Store {
  final Dio dio = Dio();
  int total = 0;

  @action
  Future<void> pay() async {
    await dio.post('/pay');
  }
}
''',
  });

  final logic = listOf(map, 'logic').single;
  expect(logic['n'], 'CartStore');
  expect(logic['k'], 'MobX store');
  expect(logic['f'], 'lib/cart_store.dart');
  expect(logic['l'], 8);
  final screen = listOf(map, 'screens').single;
  expect(screen.toString(), contains('CartStore'));
  final trigger = listOf(map, 'trig').single;
  expect(trigger['T'], 'CartStore');
  expect(trigger['m'], 'pay');
  expect(trigger['tr'].toString(), contains('/pay'));
  expect(listOf(map, 'api').single['c'], 'CartStore');
}
