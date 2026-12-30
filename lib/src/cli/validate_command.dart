import 'dart:convert';

import '../project/project_validator.dart';
import '../scan/atlas_config.dart';
import '../scan/project_finder.dart';
import '../scan/saved_map.dart';
import '../scan/scan_service.dart';
import 'cli_context.dart';
import 'output.dart';

/// `flutter_atlas validate`
class ValidateCommand extends AtlasCommand {
  ValidateCommand(super.context) {
    argParser.addFlag('json', negatable: false, help: 'Print JSON.');
  }

  @override
  String get name => 'validate';

  @override
  String get description =>
      'Check flutter_atlas.yaml, overrides and views: exit 1 on problems.';

  @override
  Future<int> run() async {
    final project = findProject(pathArgument);
    // Its warnings are problems here, so they are not printed separately.
    final config = AtlasConfig.load(project.root);
    final saved = loadSavedMap(outputFolder(project, null));
    final atlas = saved != null && !isSavedMapStale(saved, project.root, config)
        ? saved
        : await scanProject(project.root, config: config);
    final problems = validateProject(
      atlas: atlas,
      projectRoot: project.root,
      configWarnings: config.warnings,
      denyImports: config.denyImports,
      panel: config.panel,
    );

    if (argResults!.flag('json')) {
      context.out.writeln(
        jsonEncode({
          'ok': problems.isEmpty,
          'problems': [for (final problem in problems) problem.toJson()],
        }),
      );
    } else {
      for (final problem in problems) {
        context.out.writeln(oneLine('$problem'));
      }
      context.out.writeln(
        problems.isEmpty
            ? 'No problems found.'
            : '${problems.length} '
                  '${problems.length == 1 ? 'problem' : 'problems'} found.',
      );
    }
    return problems.isEmpty ? 0 : 1;
  }
}
