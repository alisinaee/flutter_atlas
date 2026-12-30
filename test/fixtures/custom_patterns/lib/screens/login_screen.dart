import 'package:flutter/material.dart';
import 'package:house_kit/house_kit.dart';

import '../data/session_store.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => SessionStore(AppKv()).save('secret'),
        child: const Text('Sign in'),
      );
}
