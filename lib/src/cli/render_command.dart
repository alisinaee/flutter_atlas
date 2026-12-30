import 'dart:io';

import 'package:path/path.dart' as p;

import '../project/project_report.dart';
import '../scan/atlas_exception.dart';
import '../scan/project_finder.dart';
import '../scan/saved_map.dart';
import 'cli_context.dart';
import 'language_option.dart';
import 'output.dart';

/// `flutter_atlas render`
class RenderCommand extends AtlasCommand {
  RenderCommand(super.context) {
    argParser.addOption(
      'out',
      help: 'The folder that holds atlas.json; atlas.html is written there.',
    );
    addLanguagesOption(argParser);
  }

  @override
  String get name => 'render';

  @override
  String get description =>
      'Write the HTML report from the saved map, without a scan.';

  @override
  Future<int> run() async {
    final project = findProject(pathArgument);
    final folder = outputFolder(project, argResults!.option('out'));
    final config = loadConfig(project);
    final atlas = loadSavedMap(folder);
    if (atlas == null) {
      throw AtlasException(
        'No map in $folder. Run "flutter_atlas scan" first.',
      );
    }
    final languages = requestedLanguages(argResults!, atlas, context.err);
    if (isSavedMapStale(atlas, project.root, config)) {
      context.err.writeln(
        'Warning: the project changed since the map was written. '
        'Run "flutter_atlas scan" to update it.',
      );
    }
    final report = buildProjectReport(
      atlas,
      projectRoot: project.root,
      config: config,
      languages: languages,
    );
    for (final warning in report.warnings) {
      context.err.writeln(oneLine(warning));
    }
    final htmlPath = p.join(folder, 'atlas.html');
    File(htmlPath).writeAsStringSync(report.html);
    context.out.writeln('Report: $htmlPath');
    return 0;
  }
}
