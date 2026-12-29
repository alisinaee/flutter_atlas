import '../atlas.dart';
import '../diff/atlas_diff.dart';
import '../scan/atlas_exception.dart';
import '../scan/project_finder.dart';
import '../scan/scan_service.dart';
import 'cli_context.dart';
import 'output.dart';

/// `flutter_atlas diff`
class DiffCommand extends AtlasCommand {
  DiffCommand(super.context) {
    argParser.addFlag('markdown', negatable: false, help: 'Print Markdown.');
  }

  @override
  String get name => 'diff';

  @override
  String get description =>
      'Compare two atlas.json files, or one with the current project.';

  @override
  String get invocation => 'flutter_atlas diff <old.json> [new.json]';

  @override
  Future<int> run() async {
    final rest = argResults!.rest;
    if (rest.isEmpty || rest.length > 2) {
      usageException('Pass the old map, and optionally the new one.');
    }
    final before = _load(rest.first);
    final Atlas after;
    if (rest.length == 2) {
      after = _load(rest[1]);
    } else {
      final project = findProject('.');
      after = await scanProject(project.root, config: loadConfig(project));
    }
    final markdown = argResults!.flag('markdown');
    final text = formatDiff(diffAtlases(before, after), markdown: markdown);
    context.out.writeln(text.split('\n').map(oneLine).join('\n'));
    return 0;
  }

  Atlas _load(String path) {
    try {
      return Atlas.load(path);
    } on Object catch (error) {
      final reason = error is FormatException
          ? error.message
          : 'it is missing or not a map';
      throw AtlasException(
        'Could not read $path: $reason. Create it with "flutter_atlas scan".',
      );
    }
  }
}
