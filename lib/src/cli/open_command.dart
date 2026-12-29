import 'dart:io';

import 'package:path/path.dart' as p;

import '../scan/atlas_exception.dart';
import '../scan/project_finder.dart';
import 'cli_context.dart';

/// `flutter_atlas open`
class OpenCommand extends AtlasCommand {
  OpenCommand(super.context) {
    argParser
      ..addOption('file', help: 'Open at this file, such as lib/main.dart.')
      ..addOption('out', help: 'Folder given to "scan --out".');
  }

  @override
  String get name => 'open';

  @override
  String get description => 'Open the HTML report in the browser.';

  @override
  Future<int> run() async {
    final project = findProject(pathArgument);
    final folder = outputFolder(project, argResults!.option('out'));
    final report = p.join(folder, 'atlas.html');
    if (!File(report).existsSync()) {
      throw AtlasException(
        'There is no report at $report. Run "flutter_atlas scan" first.',
      );
    }

    var target = report;
    final file = argResults!.option('file');
    if (file != null) {
      final relative = p.posix.joinAll(
        p.split(p.relative(p.join(project.root, file), from: project.root)),
      );
      if (!File(p.join(project.root, relative)).existsSync()) {
        context.err.writeln('Warning: $relative is not in the project.');
      }
      // Systems drop "#..." from file paths, so a small page redirects there.
      target = p.join(folder, 'open.html');
      final address = 'atlas.html#file=${Uri.encodeComponent(relative)}';
      File(target).writeAsStringSync(
        '<!DOCTYPE html><meta charset="utf-8">'
        '<meta http-equiv="refresh" content="0;url=$address">\n',
      );
    }

    if (await context.launch(target)) {
      context.out.writeln('Opened $report');
      return 0;
    }
    throw AtlasException('Could not start a browser. Open $target yourself.');
  }
}
