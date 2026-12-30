/// Reads files of a scanned project safely: only inside the project, only up
/// to a size limit, and never through a link that leaves it.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

/// Larger files are not read.
const int maxTextFileBytes = 2 * 1024 * 1024;

const int _maxFilesPerFolder = 1000;

/// Whether [path], after following links, lies inside [root].
bool isInsideProject(String root, FileSystemEntity entity) {
  try {
    return p.isWithin(
      Directory(root).resolveSymbolicLinksSync(),
      entity.resolveSymbolicLinksSync(),
    );
  } on FileSystemException {
    return false;
  }
}

/// The text of the project-relative [path], or `null` when it is missing,
/// outside the project, too large or not UTF-8.
String? readProjectFile(String root, String path) {
  final file = File(p.join(root, path));
  if (!isInsideProject(root, file)) return null;
  try {
    if (file.lengthSync() > maxTextFileBytes) return null;
    return file.readAsStringSync();
  } on FileSystemException {
    return null;
  }
}

/// Sorted project-relative POSIX paths of the files under [folder]. Links are
/// not followed.
List<String> listProjectFiles(
  String root,
  String folder, {
  bool recursive = false,
}) {
  final directory = Directory(p.join(root, folder));
  if (!directory.existsSync() || !isInsideProject(root, directory)) {
    return const [];
  }
  try {
    final paths = [
      for (final entity in directory.listSync(
        recursive: recursive,
        followLinks: false,
      ))
        if (entity is File)
          p.posix.joinAll(p.split(p.relative(entity.path, from: root))),
    ]..sort();
    return paths.take(_maxFilesPerFolder).toList();
  } on FileSystemException {
    return const [];
  }
}
