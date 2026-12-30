/// Cheap fingerprints that tell the MCP server when to read the project layer
/// again. Nothing is followed out of the project and nothing is written.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

import '../project/project_file_loader.dart';
import '../scan/atlas_config.dart';
import 'staleness.dart';

/// The state of `flutter_atlas.yaml`, the overrides and the views of the
/// project at [root].
String projectLayerStamp(String root) {
  final paths = <String>[
    configFileName,
    p.posix.dirname(overridesPath),
    overridesPath,
    viewsPath,
  ];
  if (!_isBelowLink(root, viewsPath)) {
    final views = Directory(p.join(root, viewsPath));
    try {
      if (views.existsSync()) {
        paths.addAll(
          [
            for (final entry in views.listSync(followLinks: false))
              '$viewsPath/${p.basename(entry.path)}',
          ]..sort(),
        );
      }
    } on FileSystemException {
      paths.add('unlisted');
    }
  }
  return [
    for (final path in paths) '$path=${_contentState(root, path)}',
  ].join('\n');
}

/// The size and time of each of [files], relative to [root].
///
/// Absolute paths, traversal segments, and symbolic links are skipped so
/// untrusted project files cannot probe paths outside [root].
String sourceStamp(String root, Iterable<String> files) => [
  for (final file in files)
    if (_isSafeRelative(file) && !_isBelowLink(root, file))
      if (p.join(root, file) case final absolute
          when FileSystemEntity.typeSync(absolute, followLinks: false) ==
              FileSystemEntityType.file)
        if (FileStat.statSync(absolute) case final stat)
          '$file=${stat.type} ${stat.size} ${stat.modified.microsecondsSinceEpoch}',
].join('\n');

bool _isSafeRelative(String path) {
  if (path.isEmpty ||
      path.contains(r'\') ||
      path.contains('\x00') ||
      p.isAbsolute(path) ||
      p.posix.isAbsolute(path)) {
    return false;
  }
  return p.posix.split(path).every((seg) => seg != '..' && seg != '.');
}

bool _isBelowLink(String root, String path) {
  var current = root;
  for (final segment in p.posix.split(path)) {
    current = p.join(current, segment);
    if (FileSystemEntity.isLinkSync(current)) return true;
  }
  return false;
}

/// A hash for a small regular file, else what kind of thing is at [path].
String _contentState(String root, String path) {
  final absolute = p.join(root, path);
  final type = FileSystemEntity.typeSync(absolute, followLinks: false);
  if (type != FileSystemEntityType.file || _isBelowLink(root, path)) {
    return '$type';
  }
  try {
    final file = File(absolute);
    final size = file.lengthSync();
    return size > maxProjectFileBytes
        ? 'large $size'
        : sha256Hex(file.readAsBytesSync());
  } on FileSystemException {
    return 'unreadable';
  }
}
