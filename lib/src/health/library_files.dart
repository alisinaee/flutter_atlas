import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import 'context.dart';

/// Whole-project and whole-library views of the parsed sources.
extension LibraryFiles on RuleContext {
  /// Every Dart file of the project with its parse result, or `null` when any
  /// of them is unavailable, so that "nothing does this" cannot be claimed.
  Map<String, ParseStringResult>? parsedProject() {
    final result = <String, ParseStringResult>{};
    for (final file in ir) {
      final path = asString(file['f']) ?? '';
      final parsed = parseFile(path);
      if (parsed == null) return null;
      result[path] = parsed;
    }
    return result;
  }

  /// [path] and every other file of the same library (`part` / `part of`).
  Set<String> libraryOf(String path) {
    var owner = path;
    for (final directive in _directives(path)) {
      if (directive is PartOfDirective) {
        final uri = directive.uri?.stringValue;
        if (uri != null) owner = _sibling(path, uri);
      }
    }
    return {
      path,
      owner,
      for (final directive in _directives(owner))
        if (directive is PartDirective)
          if (directive.uri.stringValue case final uri?) _sibling(owner, uri),
    };
  }

  List<Directive> _directives(String path) =>
      parseFile(path)?.unit.directives ?? const [];

  String _sibling(String path, String uri) =>
      p.posix.normalize(p.posix.join(p.posix.dirname(path), uri));
}
