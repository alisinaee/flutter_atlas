/// Reading the map an earlier scan wrote.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

import '../atlas.dart';
import '../ir/ir_extractor.dart';
import '../mcp/staleness.dart';
import 'atlas_config.dart';
import 'atlas_exception.dart';

/// The map in [folder], or null when there is none.
Atlas? loadSavedMap(String folder) {
  final path = p.join(folder, 'atlas.json');
  if (!File(path).existsSync()) return null;
  try {
    return Atlas.load(path);
  } on Object {
    throw AtlasException(
      '$path cannot be read by this version. Run: flutter_atlas scan',
    );
  }
}

/// Whether the project at [root] changed since [atlas] was scanned: a source or
/// settings file that was edited, added or removed.
bool isSavedMapStale(Atlas atlas, String root, AtlasConfig config) {
  return isMapStaleForFiles(atlas, root, const []) ||
      _hasFilesOutsideMap(atlas, root, config);
}

/// Whether the project at [root] has a source or settings file that is not in
/// [atlas], so it was added after the scan. False for a map without hashes.
bool hasUnscannedFiles(Atlas atlas, String root) {
  if (atlas.meta.fileHashes.isEmpty) return false;
  try {
    return _hasFilesOutsideMap(atlas, root, AtlasConfig.load(root));
  } on AtlasException {
    // The scan accepted the settings, so they changed since.
    return true;
  } on FileSystemException {
    return true;
  }
}

bool _hasFilesOutsideMap(Atlas atlas, String root, AtlasConfig config) {
  final hashes = atlas.meta.fileHashes;
  if (!hashes.containsKey(configFileName) &&
      File(p.join(root, configFileName)).existsSync()) {
    return true;
  }
  final lib = Directory(p.join(root, 'lib'));
  if (!lib.existsSync() || FileSystemEntity.isLinkSync(lib.path)) return false;
  final realRoot = Directory(root).resolveSymbolicLinksSync();
  if (!p.isWithin(realRoot, lib.resolveSymbolicLinksSync())) return false;
  return lib
      .listSync(recursive: true, followLinks: false)
      .whereType<File>()
      .any((file) {
        final path = p.posix.joinAll(
          p.split(p.relative(file.path, from: root)),
        );
        return isScannedSource(path) &&
            !config.isExcluded(path) &&
            !hashes.containsKey(path);
      });
}
