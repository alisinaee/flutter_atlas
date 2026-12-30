import 'package:test/test.dart';

import 'fixture_dir.dart';
import 'map_fixture.dart';

List<String> _holders(Map<String, Object?> map) => [
  for (final holder in listOf(map, 'logic'))
    '${at(holder)} ${holder['k']}: ${holder['n']}',
]..sort();

List<String> _triggers(Map<String, Object?> map) => [
  for (final t in listOf(map, 'trig'))
    '${at(t)} ${t['T']}.${t['m']} ${t['e'] ?? ''} ${t['txt'] ?? ''}'
        .trimRight(),
]..sort();

void main() {
  test('signals are holders, and writing their value is a trigger', () {
    final map = mapOfFixture('signals_flutter');
    expect(
      _holders(map),
      [
        'state.dart:3 Signal: counter',
        'state.dart:4 Computed signal: doubled',
        'state.dart:5 Signal effect: stop',
        'state.dart:9 Class with signals: CartStore',
      ]..sort(),
    );
    expect(
      _triggers(map),
      [
        'counter_page.dart:16 counter.value=  Count',
        'counter_page.dart:24 CartStore.addItem  Add item',
        'counter_page.dart:28 CartStore.items.value=  Five',
        'state.dart:7 counter.value=  Reset',
      ]..sort(),
    );
    final add = listOf(map, 'trig').firstWhere((t) => t['m'] == 'addItem');
    expect('${add['tr']}', contains('items = items.value++'));
    expect((listOf(map, 'screens').single['logic']! as List).toSet(), {
      'CartStore',
      'counter',
    });
  });

  test('useState and useReducer are state of their HookWidget', () {
    final map = mapOfFixture('flutter_hooks');
    expect(
      _holders(map),
      [
        'form_page.dart:11 useState: FormPage.name',
        'form_page.dart:12 useReducer: FormPage.store',
      ]..sort(),
    );
    expect(
      _triggers(map),
      [
        'form_page.dart:20 FormPage.name.value=  Fill',
        'form_page.dart:24 FormPage.store.dispatch Clear Clear',
      ]..sort(),
    );
  });

  test('a Redux store is a holder and dispatch is a trigger', () {
    final map = mapOfFixture('redux');
    expect(_holders(map), ['main.dart:9 Redux store: Store<int>']);
    final store = listOf(map, 'logic').single;
    expect('${store['ev']}', contains('{e: Increment, h: incrementReducer}'));
    expect('${store['ev']}', contains('{e: Reset, h: resetReducer}'));
    expect(
      _triggers(map),
      [
        'counter_page.dart:13 Store<int>.dispatch Increment',
        'counter_page.dart:20 Store<int>.dispatch Reset Reset',
      ]..sort(),
    );
    expect(listOf(map, 'screens').single['logic'], ['Store<int>']);
  });
}
