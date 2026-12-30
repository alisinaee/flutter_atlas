/// Limits a project sets on its own health rules in `flutter_atlas.yaml`.
library;

import '../atlas.dart' show Severity;

/// One `deny_imports` entry.
class DenyImport {
  /// Creates an entry: files of [from] may not import files of [to].
  const DenyImport({
    required this.from,
    required this.to,
    this.reason = '',
    this.severity,
  });

  /// A layer name, `area:<name>`, or a path pattern, as written.
  final String from;

  /// The same forms as [from].
  final String to;

  /// Why the import is not allowed.
  final String reason;

  /// Lowers the default severity of a broken limit.
  final Severity? severity;
}

/// What the rules are held to. The defaults are no limits at all.
class RuleLimits {
  /// Creates limits.
  const RuleLimits({
    this.denyImports = const [],
    this.maxImportCycles,
    this.minTranslationCoverage,
  });

  /// Imports that are not allowed.
  final List<DenyImport> denyImports;

  /// The most import loops the project accepts.
  final int? maxImportCycles;

  /// The percentage of texts each language must translate.
  final num? minTranslationCoverage;
}
