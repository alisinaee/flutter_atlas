import 'dart:io';

import 'package:path/path.dart' as p;

import '../scan/atlas_exception.dart';
import 'ai_setup.dart';
import 'cli_context.dart';

/// `flutter_atlas init-ai`
class InitAiCommand extends AtlasCommand {
  InitAiCommand(super.context) {
    argParser
      ..addOption('tool', allowed: aiTools.keys, help: 'One AI tool.')
      ..addFlag(
        'write',
        negatable: false,
        help: 'Create or extend files in the project (needs --tool).',
      );
  }

  @override
  String get name => 'init-ai';

  @override
  String get description => 'Show or write the setup for AI coding tools.';

  @override
  Future<int> run() async {
    final root = p.normalize(p.absolute(pathArgument));
    final name = argResults!.option('tool');
    if (!argResults!.flag('write')) {
      for (final MapEntry(:key, :value) in aiTools.entries) {
        if (name == null || name == key) {
          context.out.writeln(describeSetup(key, value));
        }
      }
      context.out.writeln('Nothing was written. Add --write --tool <name>.');
      return 0;
    }
    if (name == null) usageException('--write needs --tool <name>.');
    if (!Directory(root).existsSync()) {
      throw AtlasException('The folder $root does not exist.');
    }
    try {
      writeSetup(root, aiTools[name]!).forEach(context.out.writeln);
    } on FileSystemException catch (error) {
      throw AtlasException(
        'Could not write ${error.path}. Check the folder permissions.',
      );
    }
    return 0;
  }
}
