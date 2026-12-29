import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:path/path.dart' as p;

import '../scan/atlas_config.dart';
import '../scan/atlas_exception.dart';
import '../scan/project_finder.dart';

/// Where commands write, so tests can capture it.
class CliContext {
  CliContext({StringSink? out, StringSink? err, this.launch = launchFile})
    : out = out ?? stdout,
      err = err ?? stderr;

  final StringSink out;
  final StringSink err;

  /// Opens a file with the system's default program.
  final Future<bool> Function(String path) launch;
}

/// Opens [path] without a shell.
Future<bool> launchFile(String path) async {
  final program = Platform.isMacOS
      ? 'open'
      : Platform.isWindows
      ? 'explorer.exe'
      : 'xdg-open';
  try {
    final result = await Process.run(program, [path]);
    // Explorer reports 1 even when it opens the file.
    return result.exitCode == 0 || Platform.isWindows;
  } on ProcessException {
    return false;
  }
}

/// Shared behaviour of the commands. [run] returns the exit code.
abstract class AtlasCommand extends Command<int> {
  AtlasCommand(this.context);

  final CliContext context;

  /// The single optional `[path]` argument, default the current folder.
  String get pathArgument {
    final rest = argResults!.rest;
    if (rest.length > 1) {
      usageException('Too many arguments: ${rest.skip(1).join(' ')}');
    }
    return rest.isEmpty ? '.' : rest.first;
  }

  /// Loads the project's settings and prints their warnings.
  AtlasConfig loadConfig(FlutterProject project) {
    final config = AtlasConfig.load(project.root);
    for (final warning in config.warnings) {
      context.err.writeln('Warning: $warning');
    }
    return config;
  }

  /// The folder for `atlas.json` and `atlas.html`.
  ///
  /// The default folder must not be a link, or a scanned project could make
  /// the scan write outside itself.
  String outputFolder(FlutterProject project, String? out) {
    if (out != null) return p.normalize(p.absolute(out));
    final folder = p.join(project.root, '.flutter_atlas');
    for (final path in [
      folder,
      for (final name in ['atlas.json', 'atlas.html', 'open.html'])
        p.join(folder, name),
    ]) {
      if (FileSystemEntity.isLinkSync(path)) {
        throw AtlasException(
          '$path is a symbolic link. Remove it or pass --out <folder>.',
        );
      }
    }
    return folder;
  }
}
