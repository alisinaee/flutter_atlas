import 'dart:convert';
import 'dart:io';

import '../atlas.dart';
import '../export/openapi_exporter.dart';
import '../mcp/staleness.dart';
import '../scan/project_finder.dart';
import '../scan/saved_map.dart';
import '../scan/scan_service.dart';
import 'cli_context.dart';

/// `flutter_atlas export`
class ExportCommand extends AtlasCommand {
  ExportCommand(super.context) {
    argParser
      ..addOption(
        'format',
        allowed: ['openapi'],
        defaultsTo: 'openapi',
        help: 'openapi: the calls the app makes, as OpenAPI 3.1 JSON.',
      )
      ..addOption('out', help: 'Write to this file instead of printing.');
  }

  @override
  String get name => 'export';

  @override
  String get description =>
      'Write what the app does in another format. Uses the saved map, or '
      'scans when there is none.';

  @override
  Future<int> run() async {
    final project = findProject(pathArgument);
    final atlas = await _atlas(project);
    final text = const JsonEncoder.withIndent(
      '  ',
    ).convert(openApiDocument(atlas));
    final out = argResults!.option('out');
    if (out == null) {
      context.out.writeln(text);
    } else {
      File(out)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('$text\n');
      context.out.writeln('Wrote $out');
    }
    return 0;
  }

  /// The saved map, or a new scan when there is none that can be read.
  Future<Atlas> _atlas(FlutterProject project) async {
    final saved = File(Atlas.defaultPath(project.root));
    // Refuses a linked output folder.
    outputFolder(project, null);
    if (saved.existsSync()) {
      try {
        final atlas = Atlas.load(saved.path);
        if (isMapStaleForFiles(atlas, project.root, const []) ||
            hasUnscannedFiles(atlas, project.root)) {
          context.err.writeln(
            'Warning: the saved map is out of date. Run "flutter_atlas scan".',
          );
        }
        return atlas;
      } on Object {
        context.err.writeln('Warning: the saved map is unreadable; scanning.');
      }
    }
    return scanProject(project.root, config: loadConfig(project));
  }
}
