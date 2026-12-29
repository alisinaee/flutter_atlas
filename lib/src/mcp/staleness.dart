import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../atlas.dart';

/// Lower-case hexadecimal SHA-256 of [bytes], as stored in
/// [AtlasMeta.fileHashes].
String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

/// Returns `true` if any file in [relativeFiles] (or all files in
/// [AtlasMeta.fileHashes] when [relativeFiles] is empty) no longer matches its
/// recorded SHA-256 hash on disk.
bool isMapStaleForFiles(
  Atlas atlas,
  String projectRoot,
  Iterable<String> relativeFiles,
) {
  final hashes = atlas.meta.fileHashes;
  if (hashes.isEmpty) {
    return false;
  }

  final rootDir = Directory(projectRoot);
  if (!rootDir.existsSync()) {
    return false;
  }
  final resolvedRoot = rootDir.resolveSymbolicLinksSync();

  final targets = relativeFiles.isEmpty ? hashes.keys : relativeFiles;
  for (final rawRel in targets) {
    final normalizedRel = p.posix.normalize(rawRel.replaceAll('\\', '/'));
    final expectedRaw = hashes[rawRel] ?? hashes[normalizedRel];
    if (expectedRaw == null) {
      continue;
    }
    final expected = _normalizeHashValue(expectedRaw);
    if (expected.isEmpty) {
      return true;
    }

    final candidate = p.normalize(
      p.join(resolvedRoot, normalizedRel.replaceAll('/', p.separator)),
    );
    if (!p.isWithin(resolvedRoot, candidate)) {
      return true;
    }
    final file = File(candidate);
    if (!file.existsSync()) {
      return true;
    }
    try {
      final resolvedFile = file.resolveSymbolicLinksSync();
      if (!p.isWithin(resolvedRoot, resolvedFile)) {
        return true;
      }
      final actual = sha256Hex(File(resolvedFile).readAsBytesSync());
      if (actual != expected) {
        return true;
      }
    } on FileSystemException {
      return true;
    }
  }

  return false;
}

String _normalizeHashValue(String raw) {
  final trimmed = raw.trim().toLowerCase();
  if (trimmed.startsWith('sha256:')) {
    return trimmed.substring('sha256:'.length);
  }
  return trimmed;
}
