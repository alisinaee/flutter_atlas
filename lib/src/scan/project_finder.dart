import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'atlas_exception.dart';
import 'workspace_finder.dart';

/// How many folder levels are searched for packages of a monorepo.
const int _searchDepth = 4;

const Set<String> _skippedFolders = {
  'build',
  'ios',
  'android',
  'macos',
  'windows',
  'linux',
  'web',
  'node_modules',
};

/// The parts of a Flutter project's `pubspec.yaml` the scan needs.
class FlutterProject {
  const FlutterProject({
    required this.root,
    required this.name,
    required this.description,
  });

  /// Absolute, normalised path of the folder with `pubspec.yaml`.
  final String root;
  final String name;
  final String description;
}

/// Returns the Flutter project at [path], or explains why there is none.
FlutterProject findProject(String path) {
  final root = p.normalize(p.absolute(path));
  if (!Directory(root).existsSync()) {
    throw AtlasException(
      'The folder $root does not exist. Pass the folder of a Flutter project.',
    );
  }
  final project = _readFlutterProject(root);
  if (project != null) return project;

  final nested = _findNested(Directory(root), 1);
  if (nested.isNotEmpty) {
    final list = [
      for (final folder in nested)
        '  ${p.posix.joinAll(p.split(p.relative(folder, from: root)))}',
    ].join('\n');
    throw AtlasException(
      '$root is not a Flutter package itself, but these folders are:\n$list\n'
      'Run the command again with one of them, such as: '
      'flutter_atlas scan ${p.relative(nested.first)}'
      '${_workspaceHint(root)}',
    );
  }
  throw AtlasException(
    'No Flutter project found in $root (it needs a pubspec.yaml with a '
    'flutter dependency). Pass the folder of a Flutter project.',
  );
}

String _workspaceHint(String root) {
  final workspace = findWorkspace(root).workspace;
  return workspace != null && p.equals(workspace.root, root)
      ? '\nThis is a workspace; scan every member with: '
            'flutter_atlas scan --workspace ${p.relative(root)}'
      : '';
}

FlutterProject? _readFlutterProject(String root) {
  final file = File(p.join(root, 'pubspec.yaml'));
  if (!file.existsSync()) return null;
  final Object? document;
  try {
    document = loadYaml(file.readAsStringSync());
  } on YamlException {
    return null;
  } on FileSystemException {
    return null;
  }
  if (document is! Map) return null;
  final dependencies = document['dependencies'];
  if (dependencies is! Map || !dependencies.containsKey('flutter')) return null;
  final name = document['name'];
  final description = document['description'];
  return FlutterProject(
    root: root,
    name: name is String && name.isNotEmpty ? name : p.basename(root),
    description: description is String ? description.trim() : '',
  );
}

List<String> _findNested(Directory folder, int depth) {
  final List<Directory> children;
  try {
    children =
        folder.listSync(followLinks: false).whereType<Directory>().toList()
          ..sort((a, b) => a.path.compareTo(b.path));
  } on FileSystemException {
    return const [];
  }
  final found = <String>[];
  for (final child in children) {
    final name = p.basename(child.path);
    if (name.startsWith('.') || _skippedFolders.contains(name)) continue;
    if (_readFlutterProject(child.path) != null) found.add(child.path);
    if (depth < _searchDepth) found.addAll(_findNested(child, depth + 1));
  }
  return found;
}
