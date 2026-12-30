import 'dart:io';

import 'package:flutter_atlas/src/ir/ir_extractor.dart';
import 'package:flutter_atlas/src/texts/text_catalog.dart';
import 'package:path/path.dart' as p;

/// The text catalog of a made-up project; [files] maps paths to contents and
/// [listed] is the file list of the map.
Map<String, Object?> catalogOf(
  Map<String, String> files,
  List<String> listed, [
  void Function(String root)? prepare,
]) {
  final root = Directory.systemTemp.createTempSync('flutter_atlas_texts_');
  try {
    for (final MapEntry(key: path, value: content) in files.entries) {
      File(p.join(root.path, path))
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
    }
    prepare?.call(root.path);
    return buildTextCatalog(
      projectRoot: root.path,
      files: listed,
      ir: extractIr(root.path),
    );
  } finally {
    root.deleteSync(recursive: true);
  }
}

/// Each key as `[values, places]`, places written `file:line`.
Map<String, List<Object?>> textsOf(Map<String, Object?> catalog) => {
  for (final Map<String, Object?> entry in (catalog['keys']! as List).cast())
    entry['k']! as String: [
      entry['v'],
      [
        for (final use in (entry['u'] as List?) ?? const [])
          (use as List).join(':'),
      ],
    ],
};
