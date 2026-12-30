import '../atlas.dart';
import '../code/import_resolver.dart';
import 'context.dart';
import 'health.dart';
import 'import_selector.dart';

/// Reports imports that `deny_imports` of the configuration does not allow:
/// one finding per entry and importing file.
class DeniedImportRule extends Rule {
  const DeniedImportRule();

  @override
  String get id => 'denied-import';

  @override
  String get summary =>
      'A file imports a file or package that deny_imports in flutter_atlas.yaml '
      'forbids.';

  @override
  Iterable<Finding> run(RuleContext context) sync* {
    final entries = context.limits.denyImports;
    if (entries.isEmpty) return;
    final files = <String, SelectableFile>{
      for (final file in context.codeFiles)
        asString(file['f']) ?? '': (
          path: asString(file['f']) ?? '',
          area: asString(file['a']),
          layer: asString(file['y']),
        ),
    };
    final ownPackage = asString(context.pubspecYaml?['name']);
    for (final entry in entries) {
      final from = ImportSelector.parse(entry.from);
      final to = ImportSelector.parse(entry.to);
      for (final file in files.values) {
        if (!from.matches(file, ownPackage)) continue;
        final denied = [
          for (final (:uri, :target, :line) in _imports(context, file.path))
            if (to.matchesImport(uri, files[target], ownPackage))
              (target ?? uri, line),
        ];
        if (denied.isNotEmpty) yield _finding(entry, file.path, denied);
      }
    }
  }

  Finding _finding(DenyImport entry, String file, List<(String, int)> denied) {
    final reason = entry.reason.isEmpty ? '' : ' ${entry.reason}';
    final targets = {for (final (target, _) in denied) target};
    return Finding(
      rule: id,
      severity: entry.severity ?? Severity.bug,
      // Part of the finding id: keep it free of counts and file names.
      title: '${entry.from} must not import ${entry.to}',
      detail: '$file imports ${targets.join(', ')}.$reason',
      evidence: [for (final (_, line) in denied) Evidence(file, line)],
      fix: 'Remove the import, or change deny_imports if it is meant.',
    );
  }

  /// The imports and exports of [file]: the URI, the project file it leads to
  /// (null for another package) and the line of the directive.
  List<({String uri, String? target, int line})> _imports(
    RuleContext context,
    String file,
  ) {
    final parsed = context.parseFile(file);
    if (parsed == null) return const [];
    final packageName = asString(context.pubspecYaml?['name']);
    return [
      for (final (:uri, :line) in importDirectives(
        parsed.unit,
        parsed.lineInfo,
      ))
        if (resolveDartUri(uri: uri, fromFile: file, packageName: packageName)
            case final target when target != file)
          (uri: uri, target: target, line: line),
    ];
  }
}
