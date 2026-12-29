import 'package:test/test.dart';

import 'map_fixture.dart';

/// The Python prototype iterated hash sets and then cut lists, so which
/// entries survived a cut depended on hash order. These tests pin the Dart
/// behaviour: the survivors are chosen by source position.
void main() {
  // The map once kept only 45 triggers; the user flow needs every one.
  test('every trigger is kept', () {
    const total = 70;
    final classes = StringBuffer(r'''
class CounterCubit extends Cubit<int> {
  CounterCubit() : super(0);
  void inc() => emit(state + 1);
}
''');
    for (var i = 0; i < total; i++) {
      classes.writeln('''
class W${(total - i).toString().padLeft(2, '0')} extends StatelessWidget {
  const W${(total - i).toString().padLeft(2, '0')}({super.key});
  @override
  Widget build(BuildContext context) => TextButton(onPressed: () => context.read<CounterCubit>().inc(), child: const Text('go'));
}''');
    }
    final map = mapOfProject({
      'pubspec.yaml': 'name: demo\n',
      'lib/main.dart': classes.toString(),
    });

    expect(map['ntrig'], total);
    final kept = listOf(map, 'trig').map((t) => t['l'] as int).toList()..sort();
    expect(kept, [for (var i = 0; i < total; i++) 8 + i * 5]);
  });

  test('same project gives identical output twice', () {
    final files = {
      'pubspec.yaml': 'name: demo\n',
      'lib/main.dart': 'class A {}\n',
    };
    expect(mapOfProject(files).toString(), mapOfProject(files).toString());
  });
}
