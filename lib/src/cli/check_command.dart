import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../atlas.dart';
import '../diff/baseline.dart';
import '../diff/finding_id.dart';
import '../export/sarif_exporter.dart';
import '../health/import_selector.dart';
import '../project/project_file_loader.dart';
import '../project/project_layer.dart';
import '../scan/atlas_config.dart';
import '../scan/project_finder.dart';
import '../scan/scan_service.dart';
import 'cli_context.dart';
import 'output.dart';

/// `flutter_atlas check`
class CheckCommand extends AtlasCommand {
  CheckCommand(super.context) {
    argParser
      ..addOption(
        'fail-on',
        allowed: [for (final severity in Severity.values) severity.name],
        defaultsTo: Severity.bug.name,
        help: 'Lowest severity that fails the check.',
      )
      ..addFlag('json', negatable: false, help: 'Print JSON.')
      ..addOption(
        'format',
        allowed: ['text', 'github', 'sarif'],
        defaultsTo: 'text',
        help:
            'sarif holds every finding that is not in the baseline, including '
            'those below --fail-on. The exit code still follows --fail-on.',
      )
      ..addOption(
        'baseline',
        help: 'Ignore the findings recorded in this file.',
      )
      ..addFlag(
        'write-baseline',
        negatable: false,
        help: 'Record the current findings and exit.',
      );
  }

  @override
  String get name => 'check';

  @override
  String get description =>
      'Exit 1 when there are findings, 0 when there are none, 2 on errors.';

  @override
  Future<int> run() async {
    final args = argResults!;
    final project = findProject(pathArgument);
    final config = loadConfig(project);
    final atlas = await scanProject(project.root, config: config);
    _warnAboutDenyImports(atlas, project.root, config.denyImports);
    final view = _projectView(atlas, project.root);
    final findings = view.findings;
    final suppressed = view.suppressed.length;
    final baselinePath = args.option('baseline');

    if (args.flag('write-baseline')) {
      final path = baselinePath ?? p.join(project.root, defaultBaselineName);
      Baseline.of(findings).save(path);
      context.out.writeln(
        'Recorded ${findings.length} findings in $path'
        '${suppressed > 0 ? ' ($suppressed suppressed left out)' : ''}',
      );
      return 0;
    }

    final failOn = Severity.values.byName(args.option('fail-on')!);
    final fresh = baselinePath == null
        ? findings
        : Baseline.load(baselinePath).newFindings(findings);
    final failing = [
      for (final finding in fresh)
        if (finding.severity.index <= failOn.index) finding,
    ];

    if (args.flag('json')) {
      context.out.writeln(
        jsonEncode({
          'failOn': failOn.name,
          'total': findings.length,
          'baselined': findings.length - fresh.length,
          if (suppressed > 0) 'suppressed': suppressed,
          'findings': [
            for (final finding in failing)
              {...finding.toJson(), 'ids': findingIds(finding).keys.toList()},
          ],
        }),
      );
    } else if (args.option('format') == 'sarif') {
      final prefix = _pathInRepository(project.root);
      context.out.writeln(jsonEncode(sarifLog(fresh, pathPrefix: prefix)));
    } else if (args.option('format') == 'github') {
      final prefix = _pathInRepository(project.root);
      for (final finding in failing) {
        context.out.writeln(githubAnnotation(finding, prefix: prefix));
      }
    } else {
      for (final finding in failing) {
        context.out.writeln(findingLine(finding));
      }
      final known = findings.length - fresh.length;
      context.out.writeln(
        '${failing.length} of ${findings.length} findings fail '
        '(--fail-on ${failOn.name}${known > 0 ? ', $known in baseline' : ''}'
        '${suppressed > 0 ? ', $suppressed suppressed' : ''}).',
      );
    }
    return failing.isEmpty ? 0 : 1;
  }

  /// [atlas] without what the overrides suppress. Problems of the overrides
  /// are printed as warnings.
  ProjectView _projectView(Atlas atlas, String root) {
    final view = applyProjectLayer(
      atlas,
      ProjectLayer.load(root),
      projectRoot: root,
    );
    for (final problem in view.problems) {
      if (problem.file == overridesPath) {
        context.err.writeln(oneLine('$problem'));
      }
    }
    return view;
  }

  /// A `from` or `to` that names nothing would pass the check unnoticed.
  void _warnAboutDenyImports(
    Atlas atlas,
    String root,
    List<DenyImport> entries,
  ) {
    final areas = {
      for (final file in atlas.code['files']! as List<Object?>)
        if (file case {'a': final String area}) area,
    };
    final packages = knownPackages(root, workspace: atlas.code['ws']);
    for (final warning in denyImportWarnings(
      entries,
      areas,
      packages: packages,
    )) {
      context.err.writeln('Warning: ${oneLine(warning)}');
    }
  }

  /// Folder of the project inside its repository, so annotations find files.
  String _pathInRepository(String root) {
    var folder = root;
    while (p.dirname(folder) != folder) {
      if (FileSystemEntity.typeSync(p.join(folder, '.git')) !=
          FileSystemEntityType.notFound) {
        return folder == root
            ? ''
            : p.posix.joinAll(p.split(p.relative(root, from: folder)));
      }
      folder = p.dirname(folder);
    }
    return '';
  }
}

/// A GitHub Actions workflow command for [finding].
String githubAnnotation(Finding finding, {String prefix = ''}) {
  String data(String text) => text
      .replaceAll('%', '%25')
      .replaceAll('\r', '%0D')
      .replaceAll('\n', '%0A');
  String property(String text) =>
      data(text).replaceAll(':', '%3A').replaceAll(',', '%2C');

  final level = switch (finding.severity) {
    Severity.bug => 'error',
    Severity.risk => 'warning',
    Severity.note => 'notice',
  };
  final place = finding.evidence.first;
  final file = p.posix.join(prefix, place.file);
  return '::$level file=${property(file)},line=${place.line},'
      'title=${property('${finding.rule}: ${finding.title}')}'
      '::${data(finding.detail)}';
}
