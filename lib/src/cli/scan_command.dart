import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../atlas.dart';
import '../project/project_report.dart';
import '../scan/atlas_config.dart';
import '../scan/atlas_exception.dart';
import '../scan/project_finder.dart';
import '../scan/scan_service.dart';
import '../scan/workspace_finder.dart';
import 'ai_setup.dart';
import 'cli_context.dart';
import 'cli_runner.dart' show errorExitCode;
import 'language_option.dart';
import 'output.dart';

typedef _Scan = ({Atlas atlas, String json, String html});

/// `flutter_atlas scan`
class ScanCommand extends AtlasCommand {
  ScanCommand(super.context) {
    argParser
      ..addOption('out', help: 'Folder for atlas.json and atlas.html.')
      ..addFlag('json', negatable: false, help: 'Print the summary as JSON.')
      ..addFlag(
        'open',
        negatable: false,
        help: 'Open the report in the browser after the scan.',
      )
      ..addFlag(
        'workspace',
        negatable: false,
        help: 'Scan every Flutter package of the workspace at [path].',
      );
    addLanguagesOption(argParser);
  }

  @override
  String get name => 'scan';

  @override
  String get description => 'Scan a project and write the map and HTML report.';

  @override
  Future<int> run() async {
    if (argResults!.flag('workspace')) return _scanWorkspace();
    final project = findProject(pathArgument);
    final out = argResults!.option('out');
    final folder = outputFolder(project, out);
    final config = loadConfig(project);
    _printWorkspaceWarnings(findWorkspace(project.root));
    final scan = await _scan(project, folder, config);
    if (argResults!.flag('json')) {
      context.out.writeln(jsonEncode(_summaryJson(scan)));
    } else {
      _printSummary(scan);
      if (out == null) {
        if (!_isIgnored(project.root)) _printIgnoreTip();
        if (!hasAiSetup(project.root)) _printAiTip();
      }
    }
    if (argResults!.flag('open')) await _open(scan.html);
    return 0;
  }

  /// Opens [report]. The scan itself worked, so a failure is only a warning.
  Future<void> _open(String report) async {
    if (await context.launch(report)) return;
    context.err.writeln(
      'Warning: could not start a browser. Open $report yourself.',
    );
  }

  Future<int> _scanWorkspace() async {
    if (argResults!.option('out') != null) {
      usageException('--out cannot be used with --workspace.');
    }
    if (argResults!.flag('open')) {
      usageException('--open cannot be used with --workspace.');
    }
    final workspace = _findMembers(pathArgument);
    final asJson = argResults!.flag('json');
    final results = <Map<String, Object?>>[];
    var failed = 0;
    var tip = false;
    for (final member in workspace.members.where((m) => m.isFlutter)) {
      final label = oneLine('${member.name} (${member.path})');
      try {
        final project = findProject(member.folder);
        final folder = outputFolder(project, null);
        final config = AtlasConfig.load(project.root);
        for (final warning in config.warnings) {
          context.err.writeln('Warning: $label: ${oneLine(warning)}');
        }
        final scan = await _scan(project, folder, config);
        if (asJson) {
          results.add({'path': member.path, ..._summaryJson(scan)});
        } else {
          context.out.writeln('== $label');
          _printSummary(scan);
          context.out.writeln();
          tip = tip || !_isIgnored(project.root);
        }
      } on Object catch (error) {
        failed++;
        final message = error is AtlasException
            ? error.message
            : '$error'.split('\n').first;
        context.err.writeln('Error: $label: ${oneLine(message)}');
        results.add({
          'path': member.path,
          'name': member.name,
          'error': message,
        });
      }
    }
    if (asJson) context.out.writeln(jsonEncode(results));
    if (tip) _printIgnoreTip();
    return failed == 0 ? 0 : errorExitCode;
  }

  /// The workspace of [path], which must have a Flutter package.
  Workspace _findMembers(String path) {
    if (!Directory(path).existsSync()) {
      throw AtlasException('The folder ${p.absolute(path)} does not exist.');
    }
    final search = findWorkspace(path);
    _printWorkspaceWarnings(search);
    final workspace = search.workspace;
    if (workspace == null) {
      throw AtlasException(
        '${p.absolute(path)} is not in a workspace (no "workspace:" in '
        'pubspec.yaml and no melos packages name it).',
      );
    }
    if (!workspace.members.any((m) => m.isFlutter)) {
      throw AtlasException('The workspace has no Flutter package to scan.');
    }
    return workspace;
  }

  void _printWorkspaceWarnings(WorkspaceSearch search) {
    for (final warning in search.warnings) {
      context.err.writeln('Warning: ${oneLine(warning)}');
    }
  }

  /// Scans [project] and writes the map and report into [folder].
  Future<_Scan> _scan(
    FlutterProject project,
    String folder,
    AtlasConfig config,
  ) async {
    final atlas = await scanProject(project.root, config: config);
    final languages = requestedLanguages(argResults!, atlas, context.err);
    final jsonPath = p.join(folder, 'atlas.json');
    final htmlPath = p.join(folder, 'atlas.html');
    atlas.save(jsonPath);
    final report = buildProjectReport(
      atlas,
      projectRoot: project.root,
      config: config,
      languages: languages,
    );
    for (final warning in report.warnings) {
      context.err.writeln(oneLine(warning));
    }
    File(htmlPath).writeAsStringSync(report.html);
    return (atlas: atlas, json: jsonPath, html: htmlPath);
  }

  void _printSummary(_Scan scan) => context.out
    ..writeln(scanSummary(scan.atlas))
    ..writeln('Map:    ${scan.json}')
    ..writeln('Report: ${scan.html}');

  void _printIgnoreTip() => context.out.writeln(
    'Tip: add ".flutter_atlas/" to your .gitignore (not done for you).',
  );

  void _printAiTip() {
    final path = pathArgument;
    final target = path == '.'
        ? ''
        : path.contains(' ')
        ? '"$path" '
        : '$path ';
    context.out.writeln(
      'Next: connect your AI tool to this map with '
      '"flutter_atlas init-ai $target--tool claude --write" '
      '(or ${aiTools.keys.where((name) => name != 'claude').join(', ')}).',
    );
  }

  Map<String, Object?> _summaryJson(_Scan scan) {
    final (:atlas, :json, :html) = scan;
    return {
      'name': atlas.meta.name,
      'commit': atlas.meta.commit,
      'dirty': atlas.meta.dirty,
      'coverage': {
        for (final MapEntry(:key, :value) in coverageOf(atlas).entries)
          key: {'resolved': value.resolved, 'total': value.total},
      },
      'findings': severityCounts(atlas.findings),
      'map': json,
      'report': html,
    };
  }

  /// Whether a `.gitignore` at or above [root] already names the folder.
  bool _isIgnored(String root) {
    var folder = root;
    while (true) {
      final ignore = File(p.join(folder, '.gitignore'));
      if (ignore.existsSync() &&
          String.fromCharCodes(
            ignore.readAsBytesSync(),
          ).contains('.flutter_atlas')) {
        return true;
      }
      final isRepositoryRoot = Directory(p.join(folder, '.git')).existsSync();
      if (isRepositoryRoot || p.dirname(folder) == folder) return false;
      folder = p.dirname(folder);
    }
  }
}
