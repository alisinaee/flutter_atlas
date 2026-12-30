/// Finds the workspace (pub `workspace:` or melos) above a package.
///
/// Reads `pubspec.yaml` and `melos.yaml` only. Symbolic links are never
/// followed and nothing outside the workspace root is a member.
library;

import 'dart:io';

import 'package:glob/glob.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// How many folders one search lists or checks while looking for members.
const int maxWorkspaceFolders = 5000;

/// How deep a `**` entry is followed.
const int _maxGlobDepth = 8;

/// Larger settings files are not read.
const int _maxYamlBytes = 512 * 1024;

const Set<String> _skippedFolders = {'build', 'node_modules'};

final RegExp _globCharacters = RegExp(r'[*?\[{]');

/// Which tool describes the workspace.
enum WorkspaceKind {
  /// A `workspace:` list in a `pubspec.yaml`.
  pub,

  /// `packages:` of `melos.yaml`, or of `melos:` in a `pubspec.yaml`.
  melos,
}

/// One package of a workspace.
class WorkspaceMember {
  const WorkspaceMember({
    required this.name,
    required this.path,
    required this.folder,
    required this.isFlutter,
  });

  /// The package name of its `pubspec.yaml`.
  final String name;

  /// Posix path from the workspace root, `.` for the root itself.
  final String path;

  /// Absolute, normalised path.
  final String folder;

  /// Whether it depends on `flutter`.
  final bool isFlutter;
}

/// A workspace and its members, ordered by path.
class Workspace {
  const Workspace({
    required this.root,
    required this.kind,
    required this.members,
  });

  /// Absolute, normalised path.
  final String root;
  final WorkspaceKind kind;
  final List<WorkspaceMember> members;
}

/// What [findWorkspace] found, and what it could not read.
class WorkspaceSearch {
  const WorkspaceSearch(this.workspace, this.warnings);

  final Workspace? workspace;
  final List<String> warnings;
}

/// The workspace of the folder [from]: the nearest folder at or above it whose
/// `workspace:` list names it, else the nearest whose melos packages do. A
/// workspace defined in [from] itself counts too. The search stops at the
/// repository root (the folder with `.git`).
WorkspaceSearch findWorkspace(String from) {
  final start = p.normalize(p.absolute(from));
  final reader = _Reader();
  for (final kind in WorkspaceKind.values) {
    for (final folder in _upwards(start)) {
      final entries = reader.entries(folder, kind);
      if (entries == null) continue;
      final members = reader.members(folder, kind, entries);
      if (p.equals(folder, start) ||
          members.any((m) => p.equals(m.folder, start))) {
        final workspace = Workspace(root: folder, kind: kind, members: members);
        return WorkspaceSearch(workspace, reader.warnings.toList());
      }
    }
  }
  return WorkspaceSearch(null, reader.warnings.toList());
}

Iterable<String> _upwards(String start) sync* {
  var folder = start;
  while (true) {
    yield folder;
    final git = FileSystemEntity.typeSync(p.join(folder, '.git'));
    if (git != FileSystemEntityType.notFound || p.dirname(folder) == folder) {
      return;
    }
    folder = p.dirname(folder);
  }
}

/// The package globs of one workspace definition.
typedef _Entries = ({List<String> include, List<String> exclude});

class _Reader {
  final Set<String> warnings = {};
  int _folders = 0;

  /// The package entries [folder] defines for [kind], or null.
  _Entries? entries(String folder, WorkspaceKind kind) {
    final pubspec = _yaml(p.join(folder, 'pubspec.yaml'));
    if (kind == WorkspaceKind.pub) {
      final include = _strings(pubspec?['workspace'], folder, 'workspace');
      return include.isEmpty ? null : (include: include, exclude: const []);
    }
    final melos = _yaml(p.join(folder, 'melos.yaml')) ?? pubspec?['melos'];
    if (melos is! Map) return null;
    final include = _strings(melos['packages'], folder, 'packages');
    if (include.isEmpty) return null;
    final exclude = _strings(melos['ignore'], folder, 'ignore');
    return (include: include, exclude: exclude);
  }

  /// The packages [entries] of the workspace at [root] name. For pub, the root
  /// package and the members of nested workspaces belong to it too.
  List<WorkspaceMember> members(
    String root,
    WorkspaceKind kind,
    _Entries entries,
  ) {
    final excluded = [for (final entry in entries.exclude) ?_glob(entry)];
    final found = <String, WorkspaceMember>{};
    final pending = <String>[
      if (kind == WorkspaceKind.pub) '.',
      ..._expand(root, '.', entries.include),
    ];
    for (var i = 0; i < pending.length; i++) {
      final path = pending[i];
      if (found.containsKey(path) || excluded.any((g) => g(path))) continue;
      final folder = path == '.'
          ? root
          : p.normalize(p.joinAll([root, ...p.posix.split(path)]));
      final pubspec = _yaml(p.join(folder, 'pubspec.yaml'));
      final name = pubspec?['name'];
      if (name is! String || name.isEmpty) continue;
      final dependencies = pubspec!['dependencies'];
      found[path] = WorkspaceMember(
        name: name,
        path: path,
        folder: folder,
        isFlutter: dependencies is Map && dependencies.containsKey('flutter'),
      );
      if (kind == WorkspaceKind.pub && path != '.') {
        final nested = _strings(pubspec['workspace'], folder, 'workspace');
        pending.addAll(_expand(root, path, nested));
      }
    }
    return found.values.toList()..sort((a, b) => a.path.compareTo(b.path));
  }

  /// The folders, relative to [root], that [patterns] written in the folder
  /// [base] name.
  List<String> _expand(String root, String base, List<String> patterns) {
    final found = <String>[];
    for (final pattern in patterns) {
      if (p.posix.isAbsolute(pattern) ||
          p.windows.isAbsolute(pattern) ||
          pattern.contains(r'\')) {
        continue;
      }
      final path = p.posix.normalize(p.posix.join(base, pattern));
      if (p.posix.isAbsolute(path) || path == '..' || path.startsWith('../')) {
        continue;
      }
      if (!path.contains(_globCharacters)) {
        if (_isPlainFolder(root, path)) found.add(path);
        continue;
      }
      final matches = _glob(path);
      if (matches == null) continue;
      final segments = p.posix.split(path);
      final literal = segments
          .takeWhile((s) => !s.contains(_globCharacters))
          .toList();
      final start = literal.isEmpty ? '.' : p.posix.joinAll(literal);
      final depth = path.contains('**')
          ? _maxGlobDepth
          : segments.length - literal.length;
      if (_isPlainFolder(root, start)) {
        _walk(root, start, depth, matches, found);
      }
    }
    return found;
  }

  void _walk(
    String root,
    String folder,
    int depth,
    bool Function(String) matches,
    List<String> found,
  ) {
    if (matches(folder)) found.add(folder);
    if (depth == 0) return;
    final List<Directory> children;
    try {
      final dirPath = folder == '.'
          ? root
          : p.joinAll([root, ...p.posix.split(folder)]);
      children = Directory(
        dirPath,
      ).listSync(followLinks: false).whereType<Directory>().toList();
    } on FileSystemException {
      return;
    }
    children.sort((a, b) => a.path.compareTo(b.path));
    for (final child in children) {
      final name = p.basename(child.path);
      if (name.startsWith('.') || _skippedFolders.contains(name)) continue;
      if (++_folders > maxWorkspaceFolders) {
        warnings.add(
          'More than $maxWorkspaceFolders folders below $root; some workspace '
          'members may be missing.',
        );
        return;
      }
      final path = folder == '.' ? name : '$folder/$name';
      _walk(root, path, depth - 1, matches, found);
    }
  }

  /// Whether [path] is a folder below [root] with no link on the way.
  bool _isPlainFolder(String root, String path) {
    var folder = root;
    for (final segment in p.posix.split(path)) {
      if (segment == '.') continue;
      folder = p.join(folder, segment);
      if (!p.isWithin(root, folder)) return false;
      final type = FileSystemEntity.typeSync(folder, followLinks: false);
      if (type != FileSystemEntityType.directory) return false;
    }
    return true;
  }

  /// A matcher for one entry, where `**/` may also stand for nothing.
  bool Function(String)? _glob(String pattern) {
    try {
      final globs = [
        Glob(pattern, context: p.posix),
        if (pattern.startsWith('**/'))
          Glob(pattern.substring(3), context: p.posix),
      ];
      return (path) => globs.any((glob) => glob.matches(path));
    } on FormatException {
      warnings.add('"$pattern" is not a valid workspace pattern; ignored.');
      return null;
    }
  }

  List<String> _strings(Object? value, String folder, String key) {
    if (value == null) return const [];
    if (value is! List) {
      warnings.add('"$key" in $folder is not a list; ignored.');
      return const [];
    }
    return [
      for (final item in value)
        if (item is String && item.isNotEmpty) item,
    ];
  }

  /// The map in the file at [path]; null when there is none to read.
  Map<Object?, Object?>? _yaml(String path) {
    if (FileSystemEntity.typeSync(path, followLinks: false) !=
        FileSystemEntityType.file) {
      return null;
    }
    try {
      final file = File(path);
      if (file.lengthSync() > _maxYamlBytes) {
        warnings.add('$path is too large to read.');
        return null;
      }
      final document = loadYaml(file.readAsStringSync());
      return document is Map ? document : null;
    } on YamlException {
      warnings.add('$path is not valid YAML; no workspace read from it.');
    } on FileSystemException {
      warnings.add('$path could not be read.');
    }
    return null;
  }
}
