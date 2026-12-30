import 'package:flutter/material.dart';

import 'counter_page.dart';
import 'own.dart';

void main() {
  useOwn();
  runApp(const MaterialApp(home: CounterPage()));
}
