/// Syntax-only IR extraction entry point for a Flutter/Dart project.
library;

import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'ir_models.dart';
import 'ir_visitor.dart';

final RegExp _generatedFilePattern = RegExp(r'\.(g|freezed)\.dart$');

/// Extracts syntax-only per-file IR maps from all non-generated Dart files under
/// `<projectRoot>/lib`.
///
/// Files with syntax errors still produce an IR entry with their diagnostic
/// count in `'err'`. Unreadable files are recorded with `'err': 1` and
/// `'readError'` instead of aborting the run. Returns an empty list if `lib/`
/// does not exist.
List<Map<String, Object?>> extractIr(String projectRoot) {
  final rootPath = p.normalize(Directory(projectRoot).absolute.path);
  final libDir = Directory(p.join(rootPath, 'lib'));
  // Links are not followed: they may lead anywhere on the machine.
  if (!libDir.existsSync() ||
      !p.isWithin(
        Directory(rootPath).resolveSymbolicLinksSync(),
        libDir.resolveSymbolicLinksSync(),
      )) {
    return [];
  }

  final files = libDir
      .listSync(recursive: true, followLinks: false)
      .whereType<File>()
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  final results = <Map<String, Object?>>[];
  for (final file in files) {
    final relativePath = _toPosixRelative(file.path, rootPath);
    if (!_shouldIncludeFile(relativePath)) {
      continue;
    }
    results.add(_extractFile(file, relativePath).toJson());
  }
  return results;
}

String _toPosixRelative(String filePath, String rootPath) {
  final relative = p.relative(filePath, from: rootPath);
  return p.posix.joinAll(p.split(relative));
}

bool _shouldIncludeFile(String relativePath) {
  return relativePath.endsWith('.dart') &&
      !_generatedFilePattern.hasMatch(relativePath) &&
      !relativePath.startsWith('lib/l10n');
}

FileIr _extractFile(File file, String relativePath) {
  final String content;
  try {
    content = file.readAsStringSync();
  } on Object catch (error) {
    return FileIr(
      file: relativePath,
      lines: 0,
      errorCount: 1,
      readError: error.toString(),
      imports: const [],
      classes: const [],
      vars: const [],
      refs: const [],
      funcs: const [],
      strs: const [],
    );
  }

  final parseResult = parseString(
    content: content,
    throwIfDiagnostics: false,
    featureSet: FeatureSet.latestLanguageVersion(),
  );
  final visitor = IrAstVisitor(parseResult.lineInfo, relativePath);
  parseResult.unit.accept(visitor);

  final imports = parseResult.unit.directives
      .whereType<NamespaceDirective>()
      .map((directive) => directive.uri.stringValue)
      .toList();

  return FileIr(
    file: relativePath,
    lines: parseResult.lineInfo.lineCount,
    errorCount: parseResult.errors.length,
    imports: imports,
    classes: visitor.classes,
    vars: visitor.vars,
    refs: visitor.refs,
    funcs: visitor.funcs,
    strs: visitor.strs,
  );
}
