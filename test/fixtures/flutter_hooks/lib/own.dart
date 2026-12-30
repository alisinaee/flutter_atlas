/// A project `useState`, without the package.
import 'package:flutter/material.dart';

class Value {
  int value = 0;
}

class HookWidget extends StatelessWidget {
  const HookWidget({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox();
}

Value useState(int start) => Value();

class OwnPage extends HookWidget {
  const OwnPage({super.key});

  @override
  Widget build(BuildContext context) {
    final count = useState(0);
    return TextButton(
      onPressed: () => count.value++,
      child: const Text('Own'),
    );
  }
}
