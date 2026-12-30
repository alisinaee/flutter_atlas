/// Safe reading of the files of a project layer.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'project_problem.dart';

/// Where the overrides are, relative to the project root.
const String overridesPath = 'flutter_atlas/overrides.json';

/// Where the custom views are, relative to the project root.
const String viewsPath = 'flutter_atlas/views';

/// Files larger than this are not read.
const int maxProjectFileBytes = 256 * 1024;

/// The most custom views a project may have.
const int maxViews = 20;

/// Version of the project file formats.
const int projectFileSchema = 1;

/// One project file: its parsed object, or why it could not be read.
class ProjectFile {
  const ProjectFile(this.path, {this.json, this.problem});

  /// Project-relative path with forward slashes.
  final String path;
  final Map<String, Object?>? json;
  final ProjectProblem? problem;

  /// The file name without `.json`.
  String get stem => p.posix.basenameWithoutExtension(path);
}

/// Every project file that was found.
class ProjectFiles {
  const ProjectFiles({
    this.overrides,
    this.views = const [],
    this.problems = const [],
  });

  /// Null when the project has no overrides file.
  final ProjectFile? overrides;

  /// Sorted by file name.
  final List<ProjectFile> views;

  /// Problems that belong to no single file in [views] or [overrides].
  final List<ProjectProblem> problems;
}

/// Reads `flutter_atlas/` below [projectRoot] without following any link.
///
/// Never throws: everything that cannot be read becomes a [ProjectProblem].
ProjectFiles loadProjectFiles(String projectRoot) {
  final problems = <ProjectProblem>[];
  final overrides = _read(projectRoot, overridesPath);
  final views = <ProjectFile>[
    for (final path in _viewPaths(projectRoot, problems))
      ?_read(projectRoot, path),
  ];
  return ProjectFiles(overrides: overrides, views: views, problems: problems);
}

/// The first part of [path] below [root] that is a symbolic link, or null.
String? _linkIn(String root, String path) {
  var current = root;
  for (final segment in p.posix.split(path)) {
    current = p.join(current, segment);
    if (FileSystemEntity.isLinkSync(current)) return segment;
  }
  return null;
}

List<String> _viewPaths(String root, List<ProjectProblem> problems) {
  // A link above the folder is reported once, not once per file in it.
  final link = _linkIn(root, viewsPath);
  if (link != null) {
    problems.add(
      ProjectProblem.error(
        viewsPath,
        '"$link" is a symbolic link and is not followed',
      ),
    );
    return const [];
  }
  final folder = p.join(root, viewsPath);
  if (FileSystemEntity.typeSync(folder) == FileSystemEntityType.notFound) {
    return const [];
  }
  try {
    final names = [
      for (final entry in Directory(folder).listSync(followLinks: false))
        if (entry.path.endsWith('.json')) p.basename(entry.path),
    ]..sort();
    if (names.length > maxViews) {
      problems.add(
        ProjectProblem.error(
          viewsPath,
          'has ${names.length} views; only the first $maxViews are read',
        ),
      );
    }
    return [for (final name in names.take(maxViews)) '$viewsPath/$name'];
  } on FileSystemException catch (error) {
    problems.add(
      ProjectProblem.error(viewsPath, 'cannot be listed: ${error.message}'),
    );
    return const [];
  }
}

/// Null when there is nothing at [path].
ProjectFile? _read(String root, String path) {
  ProjectFile broken(String message, {int? line}) => ProjectFile(
    path,
    problem: ProjectProblem.error(path, message, line: line),
  );

  final link = _linkIn(root, path);
  if (link != null) {
    return broken('"$link" is a symbolic link and is not followed');
  }
  final absolute = p.join(root, path);
  final type = FileSystemEntity.typeSync(absolute);
  if (type == FileSystemEntityType.notFound) return null;
  if (type != FileSystemEntityType.file) return broken('is not a file');

  try {
    final file = File(absolute);
    if (file.lengthSync() > maxProjectFileBytes) {
      return broken('is larger than ${maxProjectFileBytes ~/ 1024} KB');
    }
    return _decode(path, utf8.decode(file.readAsBytesSync()));
  } on FileSystemException catch (error) {
    return broken('cannot be read: ${error.message}');
  } on FormatException {
    return broken('is not UTF-8 text');
  }
}

ProjectFile _decode(String path, String text) {
  ProjectFile broken(String message, {int? line}) => ProjectFile(
    path,
    problem: ProjectProblem.error(path, message, line: line),
  );

  final source = text.startsWith('\uFEFF') ? text.substring(1) : text;
  final Object? json;
  try {
    json = jsonDecode(source);
  } on FormatException catch (error) {
    final offset = error.offset;
    return broken(
      'is not valid JSON: ${error.message}',
      line: offset == null
          ? null
          : '\n'.allMatches(source.substring(0, offset)).length + 1,
    );
  }
  if (json is! Map<String, Object?>) return broken('must hold a JSON object');
  if (json['schema'] != projectFileSchema) {
    return broken('"schema" must be $projectFileSchema');
  }
  return ProjectFile(path, json: json);
}
