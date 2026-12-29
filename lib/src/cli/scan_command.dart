import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../atlas.dart';
import '../report/html_report.dart';
import '../scan/project_finder.dart';
import '../scan/scan_service.dart';
import 'cli_context.dart';
import 'output.dart';

/// `flutter_atlas scan`
class ScanCommand extends AtlasCommand {
  ScanCommand(super.context) {
    argParser
      ..addOption('out', help: 'Folder for atlas.json and atlas.html.')
      ..addFlag('json', negatable: false, help: 'Print the summary as JSON.');
  }

  @override
  String get name => 'scan';

  @override
  String get description => 'Scan a project and write the map and HTML report.';

  @override
  Future<int> run() async {
    final project = findProject(pathArgument);
    final out = argResults!.option('out');
    final folder = outputFolder(project, out);
    final atlas = await scanProject(project.root, config: loadConfig(project));
    final jsonPath = p.join(folder, 'atlas.json');
    final htmlPath = p.join(folder, 'atlas.html');
    atlas.save(jsonPath);
    File(
      htmlPath,
    ).writeAsStringSync(renderHtml(atlas, projectRoot: project.root));

    if (argResults!.flag('json')) {
      context.out.writeln(jsonEncode(_summaryJson(atlas, jsonPath, htmlPath)));
      return 0;
    }
    context.out
      ..writeln(scanSummary(atlas))
      ..writeln('Map:    $jsonPath')
      ..writeln('Report: $htmlPath');
    if (out == null && !_isIgnored(project.root)) {
      context.out.writeln(
        'Tip: add ".flutter_atlas/" to your .gitignore (not done for you).',
      );
    }
    return 0;
  }

  Map<String, Object?> _summaryJson(Atlas atlas, String json, String html) => {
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
