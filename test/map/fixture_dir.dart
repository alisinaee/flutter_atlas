import 'dart:io';

import 'package:path/path.dart' as p;

import 'map_fixture.dart';

/// The map of the fixture project `test/fixtures/<name>`.
Map<String, Object?> mapOfFixture(String name) {
  final root = p.join('test', 'fixtures', name);
  return mapOfProject({
    'pubspec.yaml': 'name: $name\n',
    for (final file in Directory(
      p.join(root, 'lib'),
    ).listSync().whereType<File>())
      'lib/${p.basename(file.path)}': file.readAsStringSync(),
  });
}

/// `(file, line)` as `file:line`.
String at(Map<String, Object?> fact) =>
    '${(fact['f']! as String).replaceFirst('lib/', '')}:${fact['l']}';
