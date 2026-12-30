/// The `code.ws` section: the workspace and the imports of its members.
library;

import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:path/path.dart' as p;

import '../scan/parsed_sources.dart';
import '../scan/workspace_finder.dart';
import 'import_resolver.dart';

/// Builds `code.ws` for the package at [packageRoot].
///
/// [files] are the paths of `code.files`, in order. Each import of another
/// member is `[q, line, member, target]`: the importing file, the line of the
/// directive, the member's name and the imported file inside it (left out when
/// it does not exist). When [sources] is provided, already-parsed ASTs are
/// reused instead of re-reading files from disk.
Map<String, Object?> buildWorkspaceSection({
  required Workspace workspace,
  required String packageRoot,
  required List<String> files,
  required List<Map<String, Object?>> ir,
  ParsedSources? sources,
}) {
  final others = {
    for (final member in workspace.members)
      if (member.folder != packageRoot) member.name: member,
  };
  final importing = {
    for (final record in ir)
      if (record['imports'] case final List<Object?> imports
          when imports.any(
            (uri) => uri is String && others.containsKey(_packageOf(uri)),
          ))
        record['f'],
  };
  return {
    'kind': workspace.kind.name,
    'members': [
      for (final member in workspace.members)
        {'n': member.name, 'p': member.path},
    ],
    'imp': [
      for (final (q, file) in files.indexed)
        if (importing.contains(file))
          for (final (:uri, :line) in _directives(
            p.join(packageRoot, file),
            sources?[file],
          ))
            if (others[_packageOf(uri)] case final member?)
              [q, line, member.name, ?_target(uri, member)],
    ],
  };
}

String? _packageOf(String uri) => extractPackageName(uri);

List<({String uri, int line})> _directives(String path, ParsedFile? cached) {
  final existing = cached?.result;
  if (existing != null) {
    return importDirectives(existing.unit, existing.lineInfo);
  }
  final String content;
  try {
    content = File(path).readAsStringSync();
  } on FileSystemException {
    return const [];
  }
  final parsed = parseString(
    content: content,
    throwIfDiagnostics: false,
    featureSet: FeatureSet.latestLanguageVersion(),
  );
  return importDirectives(parsed.unit, parsed.lineInfo);
}

/// The file of [member] that [uri] names, when it is a real file in its `lib/`.
String? _target(String uri, WorkspaceMember member) {
  final rest = uri.substring(uri.indexOf('/') + 1);
  final target = p.posix.normalize('lib/$rest');
  if (!target.startsWith('lib/')) return null;
  var path = member.folder;
  for (final segment in p.posix.split(target)) {
    path = p.join(path, segment);
    if (FileSystemEntity.isLinkSync(path)) return null;
  }
  return File(path).existsSync() ? target : null;
}
