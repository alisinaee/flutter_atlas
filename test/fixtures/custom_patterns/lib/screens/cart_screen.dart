import 'package:flutter/material.dart';
import 'package:house_kit/house_kit.dart' as kit;

import '../state/cart_controller.dart';
import 'checkout_screen.dart';

class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = CartController();
    return Column(children: [
      TextButton(
        onPressed: () => kit.AppNav.open(const CheckoutScreen()),
        child: const Text('Checkout'),
      ),
      TextButton(
        onPressed: () => controller.submit(),
        child: const Text('Save cart'),
      ),
    ]);
  }
}
