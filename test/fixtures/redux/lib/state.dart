import 'package:redux/redux.dart';

import 'own.dart' show useOwn;

class Increment {}

class Reset {}

int resetReducer(int state, Reset action) => 0;

int incrementReducer(int state, dynamic action) {
  if (action is Increment) return state + 1;
  return state;
}

final counterReducer = combineReducers<int>([
  incrementReducer,
  TypedReducer<int, Reset>(resetReducer).call,
]);

void checkOwn() => useOwn();
