import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

class Clear {}

class FormPage extends HookWidget {
  const FormPage({super.key});

  @override
  Widget build(BuildContext context) {
    final name = useState('');
    final store = useReducer<int, Object?>(
      (state, action) => state + 1,
      initialState: 0,
      initialAction: null,
    );
    return Column(
      children: [
        TextButton(
          onPressed: () => name.value = 'Ann',
          child: const Text('Fill'),
        ),
        TextButton(
          onPressed: () => store.dispatch(Clear()),
          child: const Text('Clear'),
        ),
      ],
    );
  }
}
