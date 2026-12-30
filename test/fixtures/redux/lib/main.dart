import 'package:flutter/material.dart';
import 'package:flutter_redux/flutter_redux.dart';
import 'package:redux/redux.dart';

import 'counter_page.dart';
import 'state.dart';

void main() {
  final store = Store<int>(counterReducer, initialState: 0);
  runApp(StoreProvider<int>(
    store: store,
    child: const MaterialApp(home: CounterPage()),
  ));
}
