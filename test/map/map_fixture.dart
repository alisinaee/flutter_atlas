import 'dart:io';

import 'package:flutter_atlas/src/ir/ir_extractor.dart';
import 'package:flutter_atlas/src/map/map_builder.dart';
import 'package:path/path.dart' as p;

/// Builds a project map for a tiny made-up project written to a temp dir.
///
/// [files] maps project-relative paths to file contents. Dart files go through
/// the real IR extractor, so tests exercise the same input shape as production.
Map<String, Object?> mapOfProject(Map<String, String> files) {
  final dir = Directory.systemTemp.createTempSync('flutter_atlas_map_test_');
  try {
    for (final entry in files.entries) {
      final file = File(p.join(dir.path, entry.key));
      file.parent.createSync(recursive: true);
      file.writeAsStringSync(entry.value);
    }
    final ir = extractIr(dir.path);
    return buildMap(
      ir: ir,
      projectRoot: dir.path,
      info: const ProjectInfo(
        name: 'Demo',
        repo: 'acme/demo',
        description: 'Demo app',
      ),
    );
  } finally {
    dir.deleteSync(recursive: true);
  }
}

/// Reads a list-valued top-level key as typed maps.
List<Map<String, Object?>> listOf(Map<String, Object?> map, String key) => [
      for (final item in (map[key] as List<Object?>? ?? const []))
        (item as Map).cast<String, Object?>(),
    ];
