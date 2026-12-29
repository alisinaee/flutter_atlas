import 'dart:io';

import 'package:flutter_atlas/src/cli/cli_runner.dart';

Future<void> main(List<String> arguments) async {
  exitCode = await runCli(arguments);
}
