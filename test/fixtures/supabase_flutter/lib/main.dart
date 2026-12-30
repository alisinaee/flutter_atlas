import 'package:flutter/material.dart';

import 'own.dart';
import 'todo_page.dart';

void main() {
  useOwn();
  runApp(const MaterialApp(home: TodoPage()));
}
