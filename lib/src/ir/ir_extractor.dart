/// Syntax-only IR extraction entry point for a Flutter/Dart project.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../scan/parsed_sources.dart';
import 'ir_models.dart';
import 'ir_visitor.dart';

export '../scan/parsed_sources.dart' show isScannedSource;

/// Extracts syntax-only per-file IR maps from all non-generated Dart files under
/// `<projectRoot>/lib`.
///
/// Files with syntax errors still produce an IR entry with their diagnostic
/// count in `'err'`. Unreadable files are recorded with `'err': 1` and
/// `'readError'` instead of aborting the run. Returns an empty list if `lib/`
/// does not exist. Pass [sources] of the same project to reuse its parses.
List<Map<String, Object?>> extractIr(
  String projectRoot, {
  ParsedSources? sources,
}) {
  final parsed = sources ?? ParsedSources.load(projectRoot);
  return [for (final file in parsed.files) _extractFile(file).toJson()];
}

FileIr _extractFile(ParsedFile file) {
  final parseResult = file.result;
  if (parseResult == null) {
    return FileIr(
      file: file.path,
      lines: 0,
      errorCount: 1,
      readError: file.readError,
      imports: const [],
      classes: const [],
      vars: const [],
      refs: const [],
      funcs: const [],
      strs: const [],
    );
  }

  final visitor = IrAstVisitor(parseResult.lineInfo, file.path);
  parseResult.unit.accept(visitor);

  final imports = parseResult.unit.directives
      .whereType<NamespaceDirective>()
      .map((directive) => directive.uri.stringValue)
      .toList();

  return FileIr(
    file: file.path,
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
