import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../atlas.dart';
import '../diff/baseline.dart';
import '../diff/finding_id.dart';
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
      ..addOption('format', allowed: ['text', 'github'], defaultsTo: 'text')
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
    final atlas = await scanProject(project.root, config: loadConfig(project));
    final baselinePath = args.option('baseline');

    if (args.flag('write-baseline')) {
      final path = baselinePath ?? p.join(project.root, defaultBaselineName);
      Baseline.of(atlas.findings).save(path);
      context.out.writeln(
        'Recorded ${atlas.findings.length} findings in $path',
      );
      return 0;
    }

    final failOn = Severity.values.byName(args.option('fail-on')!);
    final fresh = baselinePath == null
        ? atlas.findings
        : Baseline.load(baselinePath).newFindings(atlas.findings);
    final failing = [
      for (final finding in fresh)
        if (finding.severity.index <= failOn.index) finding,
    ];

    if (args.flag('json')) {
      context.out.writeln(
        jsonEncode({
          'failOn': failOn.name,
          'total': atlas.findings.length,
          'baselined': atlas.findings.length - fresh.length,
          'findings': [
            for (final finding in failing)
              {...finding.toJson(), 'ids': findingIds(finding).keys.toList()},
          ],
        }),
      );
    } else if (args.option('format') == 'github') {
      final prefix = _pathInRepository(project.root);
      for (final finding in failing) {
        context.out.writeln(githubAnnotation(finding, prefix: prefix));
      }
    } else {
      for (final finding in failing) {
        context.out.writeln(findingLine(finding));
      }
      final known = atlas.findings.length - fresh.length;
      context.out.writeln(
        '${failing.length} of ${atlas.findings.length} findings fail '
        '(--fail-on ${failOn.name}${known > 0 ? ', $known in baseline' : ''}).',
      );
    }
    return failing.isEmpty ? 0 : 1;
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
