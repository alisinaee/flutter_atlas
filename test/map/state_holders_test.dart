import 'package:test/test.dart';

import 'map_fixture.dart';

const _pubspec = 'name: demo\n';

Map<String, Object?> _holder(Map<String, Object?> map, String name) =>
    listOf(map, 'logic').singleWhere((h) => h['n'] == name);

void main() {
  test('Refena notifiers are named as Refena, not Riverpod', () {
    final map = mapOfProject({
      'pubspec.yaml': _pubspec,
      'lib/main.dart': '''
import 'package:refena_flutter/refena_flutter.dart';
class CartService extends ReduxNotifier<int> { int init() => 0; }
class SettingsService extends PureNotifier<int> { int init() => 0; }
class LogService extends Notifier<int> { int init() => 0; }
''',
    });
    expect(_holder(map, 'CartService')['k'], 'Refena ReduxNotifier');
    expect(_holder(map, 'SettingsService')['k'], 'Refena PureNotifier');
    expect(_holder(map, 'LogService')['k'], 'Refena Notifier');
  });

  test('classifies bloc, cubit, riverpod, provider and GetX holders', () {
    final map = mapOfProject({
      'pubspec.yaml': _pubspec,
      'lib/main.dart': r'''
import 'package:flutter/material.dart';

class CounterCubit extends Cubit<int> {
  CounterCubit() : super(0);
  void inc() => emit(state + 1);
}

sealed class AuthEvent {}
class LoginPressed extends AuthEvent {}
class AuthBloc extends Bloc<AuthEvent, int> {
  AuthBloc() : super(0) { on<LoginPressed>(_onLogin); }
  void _onLogin(LoginPressed e, Emitter<int> emit) { emit(1); }
}

class TodoNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => [];
  void add(String t) { state = [...state, t]; }
}
final todoProvider = NotifierProvider<TodoNotifier, List<String>>(TodoNotifier.new);

class CartModel extends ChangeNotifier {
  void add() { notifyListeners(); }
}

class AuthController extends GetxController {
  var count = 0.obs;
  void login() { count.value++; }
}
''',
    });

    expect(_holder(map, 'CounterCubit')['k'], 'Cubit');
    expect(_holder(map, 'AuthBloc')['k'], 'Bloc');
    expect(_holder(map, 'TodoNotifier')['k'], 'Riverpod Notifier');
    expect(_holder(map, 'CartModel')['k'], 'ChangeNotifier');
    expect(_holder(map, 'AuthController')['k'], 'GetX controller');
    expect(map['kinds'], {
      'Cubit': 1,
      'Bloc': 1,
      'Riverpod Notifier': 1,
      'ChangeNotifier': 1,
      'GetX controller': 1,
    });
  });

  test('records emitted states, bloc event handlers and provider links', () {
    final map = mapOfProject({
      'pubspec.yaml': _pubspec,
      'lib/main.dart': r'''
class AuthBloc extends Bloc<AuthEvent, int> {
  AuthBloc() : super(0) { on<LoginPressed>(_onLogin); }
  void _onLogin(LoginPressed e, Emitter<int> emit) { emit(1); }
}
class TodoNotifier extends Notifier<List<String>> {
  @override
  List<String> build() => [];
  void add(String t) { state = [...state, t]; }
}
final todoProvider = NotifierProvider<TodoNotifier, List<String>>(TodoNotifier.new);
''',
    });

    final bloc = _holder(map, 'AuthBloc');
    expect(bloc['ev'], [
      {'e': 'LoginPressed', 'h': '_onLogin'},
    ]);
    expect(bloc['states'], ['1']);

    final notifier = _holder(map, 'TodoNotifier');
    expect(notifier['prov'], 'todoProvider');
    expect(notifier['states'], ['state = [...state, t]']);
    expect(map['prov'], {'NotifierProvider': 1});
  });

  test('widget callbacks become triggers with a traced state change', () {
    final map = mapOfProject({
      'pubspec.yaml': _pubspec,
      'lib/main.dart': r'''
class CounterCubit extends Cubit<int> {
  CounterCubit() : super(0);
  void inc() => emit(state + 1);
}
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});
  @override
  Widget build(BuildContext context) => ElevatedButton(
        onPressed: () => context.read<CounterCubit>().inc(),
        child: const Text('Go'),
      );
}
''',
    });

    final trigger = listOf(map, 'trig').single;
    expect(trigger['w'], 'HomeScreen');
    expect(trigger['T'], 'CounterCubit');
    expect(trigger['m'], 'inc');
    expect(trigger['on'], 'ElevatedButton.onPressed');
    expect(trigger['scr'], 'HomeScreen');
    expect((trigger['tr'] as Map)['ch'], [
      {'emit': 'state + 1', 'l': 3, 'src': 'state + 1'},
    ]);
    expect(map['ntrig'], 1);
  });
}
