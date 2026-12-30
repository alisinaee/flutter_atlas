import 'package:flutter/material.dart';
import 'package:house_kit/house_kit.dart';

import '../router.dart';
import '../state/cart_controller.dart';
import 'cart_screen.dart';
import 'help_sheet.dart';
import 'login_screen.dart';
import 'order_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _openOrder(Widget page) => AppNav.open(page);

  @override
  Widget build(BuildContext context) {
    final controller = CartController();
    return Column(children: [
      TextButton(
        onPressed: () => AppNav.open(const CartScreen()),
        child: const Text('Cart'),
      ),
      TextButton(
        onPressed: () => AppNav.replace(page: const LoginScreen()),
        child: const Text('Sign out'),
      ),
      TextButton(
        onPressed: () => openModal(const HelpSheet()),
        child: const Text('Help'),
      ),
      TextButton(
        onPressed: () => _openOrder(const OrderScreen()),
        child: const Text('Last order'),
      ),
      TextButton(
        onPressed: () => AppRouter.goTo(context, const ProfileScreen()),
        child: const Text('Profile'),
      ),
      TextButton(
        onPressed: () => AppNav.open(const SettingsScreen()),
        child: const Text('Settings'),
      ),
      TextButton(
        onPressed: () => controller.refresh(),
        child: const Text('Refresh'),
      ),
    ]);
  }
}
