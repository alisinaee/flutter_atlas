import 'package:flutter/material.dart';
import 'package:house_kit/house_kit.dart';

class CheckoutScreen extends StatelessWidget {
  const CheckoutScreen({super.key, this.next});

  /// Chosen by the server.
  final Widget? next;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => AppNav.open(next),
        child: const Text('Continue'),
      );
}
