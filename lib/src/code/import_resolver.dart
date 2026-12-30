/// Resolves Dart package and relative import, export, and part URIs.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/line_info.dart';
import 'package:path/path.dart' as p;

final RegExp _packageUriRx = RegExp(r'^package:(\w+)');

/// Resolves a single Dart [uri] referenced from [fromFile] into a normalized
/// `lib/...` path, or `null` if [uri] is empty or points outside the package.
String? resolveDartUri({
  required String uri,
  required String fromFile,
  required String? packageName,
}) {
  if (uri.isEmpty) {
    return null;
  }
  if (packageName != null && packageName.isNotEmpty) {
    final prefix = 'package:$packageName/';
    if (uri.startsWith(prefix)) {
      return p.posix.normalize('lib/${uri.substring(prefix.length)}');
    }
  }
  if (uri.contains(':')) {
    return null;
  }
  return p.posix.normalize(p.posix.join(p.posix.dirname(fromFile), uri));
}

/// Resolves all internal `imports`, `exports`, and `parts` of [irEntry] for
/// [filePath] against [knownFiles], excluding self-references.
Set<String> resolveFileImports({
  required Map<String, Object?> irEntry,
  required String filePath,
  required String? packageName,
  required Set<String> knownFiles,
}) {
  final resolved = <String>{};
  for (final key in const ['imports', 'exports', 'parts']) {
    final rawList = irEntry[key];
    if (rawList is! List) {
      continue;
    }
    for (final item in rawList) {
      if (item is! String || item.isEmpty) {
        continue;
      }
      final target = resolveDartUri(
        uri: item,
        fromFile: filePath,
        packageName: packageName,
      );
      if (target != null && target != filePath && knownFiles.contains(target)) {
        resolved.add(target);
      }
    }
  }
  return resolved;
}

/// The `import` and `export` directives of [unit] that name a URI, each with
/// its 1-based line.
List<({String uri, int line})> importDirectives(
  CompilationUnit unit,
  LineInfo lines,
) => [
  for (final directive in unit.directives)
    if (directive is NamespaceDirective)
      if (directive.uri.stringValue case final uri?)
        (uri: uri, line: lines.getLocation(directive.offset).lineNumber),
];

/// Extracts the package name from a `package:<name>/...` URI, if any.
String? extractPackageName(String uri) {
  final match = _packageUriRx.firstMatch(uri);
  return match?.group(1);
}
