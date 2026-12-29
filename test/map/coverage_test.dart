import 'package:test/test.dart';

import 'map_fixture.dart';

void main() {
  test('coverage is reported per category as [total, resolved]', () {
    final map = mapOfProject({
      'pubspec.yaml': 'name: demo\n',
      'lib/main.dart': r'''
class CounterCubit extends Cubit<int> {
  CounterCubit() : super(0);
  void inc() => emit(state + 1);
}
class HomeTabScreen extends StatelessWidget {
  const HomeTabScreen({super.key});
  @override
  Widget build(BuildContext context) => Column(children: [
        TextButton(onPressed: () => context.read<CounterCubit>().inc(), child: const Text('a')),
        TextButton(onPressed: () => Navigator.pushNamed(context, '/x'), child: const Text('b')),
      ]);
}
''',
    });

    final cov = map['cov'] as Map;
    expect(cov['files'], [1, 1]);
    expect(cov['trig'], [1, 1]);
    expect(cov['routes'], [1, 0]);
    expect(cov['api'], [0, 0]);
    expect(cov.containsKey('overall'), isFalse);
  });
}
