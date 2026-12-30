import 'package:flutter/material.dart';

/// A helper the scanner can already follow.
class AppRouter {
  static void goTo(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }
}
