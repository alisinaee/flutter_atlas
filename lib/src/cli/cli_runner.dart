import 'package:args/command_runner.dart';

import '../scan/atlas_exception.dart';
import '../scan/version.dart';
import 'check_command.dart';
import 'cli_context.dart';
import 'diff_command.dart';
import 'explain_command.dart';
import 'export_command.dart';
import 'init_ai_command.dart';
import 'inspect_command.dart';
import 'mcp_command.dart';
import 'open_command.dart';
import 'render_command.dart';
import 'scan_command.dart';
import 'serve_command.dart';
import 'validate_command.dart';

/// Exit code for wrong usage and for errors.
const int errorExitCode = 2;

/// Runs one command line and returns its exit code.
Future<int> runCli(List<String> arguments, {CliContext? context}) async {
  final io = context ?? CliContext();
  // Accepted anywhere on the line, so it is taken out before parsing.
  final verbose = arguments.contains('--verbose');
  final args = [
    for (final argument in arguments)
      if (argument != '--verbose') argument,
  ];
  if (args.length == 1 && args.single == '--version') {
    io.out.writeln('flutter_atlas $toolVersion');
    return 0;
  }

  final runner =
      CommandRunner<int>(
          'flutter_atlas',
          'Maps a Flutter project without running it.\n'
              'Add --verbose to see error details; --version prints the version.',
        )
        ..addCommand(CheckCommand(io))
        ..addCommand(DiffCommand(io))
        ..addCommand(ExplainCommand(io))
        ..addCommand(ExportCommand(io))
        ..addCommand(InitAiCommand(io))
        ..addCommand(InspectCommand(io))
        ..addCommand(McpCommand(io))
        ..addCommand(OpenCommand(io))
        ..addCommand(RenderCommand(io))
        ..addCommand(ScanCommand(io))
        ..addCommand(ServeCommand(io))
        ..addCommand(ValidateCommand(io));
  try {
    return await runner.run(args) ?? 0;
  } on UsageException catch (error) {
    io.err.writeln('${error.message}\n\n${error.usage}');
    return errorExitCode;
  } on AtlasException catch (error, stack) {
    io.err.writeln('Error: ${error.message}');
    if (verbose) io.err.writeln(stack);
  } on Object catch (error, stack) {
    io.err.writeln(
      'Error: ${'$error'.split('\n').first}. '
      'Run again with --verbose and report the details.',
    );
    if (verbose) io.err.writeln('$error\n$stack');
  }
  return errorExitCode;
}
