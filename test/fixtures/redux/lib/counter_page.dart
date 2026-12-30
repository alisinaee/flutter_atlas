import 'package:flutter/material.dart';
import 'package:flutter_redux/flutter_redux.dart';

import 'state.dart';

class CounterPage extends StatelessWidget {
  const CounterPage({super.key});

  @override
  Widget build(BuildContext context) => Column(
        children: [
          StoreConnector<int, VoidCallback>(
            converter: (store) => () => store.dispatch(Increment()),
            builder: (context, increment) => TextButton(
              onPressed: increment,
              child: const Text('Add'),
            ),
          ),
          TextButton(
            onPressed: () => StoreProvider.of<int>(context).dispatch(Reset()),
            child: const Text('Reset'),
          ),
        ],
      );
}
