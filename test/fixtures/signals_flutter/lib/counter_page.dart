import 'package:flutter/material.dart';
import 'package:signals_flutter/signals_flutter.dart';

import 'state.dart';

class CounterPage extends StatelessWidget {
  const CounterPage({super.key});

  @override
  Widget build(BuildContext context) {
    final cart = CartStore();
    return Column(
      children: [
        Text('${counter.watch(context)}'),
        ElevatedButton(
          onPressed: () => counter.value++,
          child: const Text('Count'),
        ),
        ElevatedButton(
          onPressed: reset,
          child: const Text('Reset'),
        ),
        ElevatedButton(
          onPressed: () => cart.addItem(),
          child: const Text('Add item'),
        ),
        ElevatedButton(
          onPressed: () => cart.items.value = 5,
          child: const Text('Five'),
        ),
      ],
    );
  }
}
