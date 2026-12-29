import 'dart:io';

import 'package:path/path.dart' as p;

/// A temporary folder with the given files, removed by [dispose].
class Fixture {
  Fixture([Map<String, String> files = const {}])
    : root = Directory.systemTemp
          .createTempSync('atlas_test_')
          .resolveSymbolicLinksSync() {
    files.forEach(write);
  }

  /// A minimal Flutter app with one empty handler and no tests.
  factory Fixture.app() =>
      Fixture({'pubspec.yaml': pubspec, 'lib/main.dart': mainDart});

  final String root;

  static const String pubspec =
      'name: tiny\ndependencies:\n  flutter:\n    sdk: flutter\n';

  static const String mainDart = '''
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: Home()));

class Home extends StatelessWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context) =>
      TextButton(onPressed: () {}, child: const Text('Hi'));
}
''';

  String path(String relative) => p.join(root, relative);

  void write(String relative, String text) {
    File(path(relative))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(text);
  }

  void dispose() => Directory(root).deleteSync(recursive: true);
}
