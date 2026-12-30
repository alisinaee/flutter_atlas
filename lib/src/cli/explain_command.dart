import 'dart:convert';

import '../map/explain.dart';
import '../mcp/safety.dart' show redactSecrets;
import '../scan/atlas_exception.dart';
import '../scan/project_finder.dart';
import 'cli_context.dart';
import 'output.dart';

/// `flutter_atlas explain`
class ExplainCommand extends AtlasCommand {
  ExplainCommand(super.context) {
    argParser
      ..addFlag('json', negatable: false, help: 'Print JSON.')
      ..addOption('project', defaultsTo: '.', help: 'The project folder.');
  }

  @override
  String get name => 'explain';

  @override
  String get description =>
      'Say what the scanner makes of the calls on one line.';

  @override
  String get invocation => 'flutter_atlas explain <file:line> [--json]';

  @override
  Future<int> run() async {
    final (file, line) = _place();
    final project = findProject(argResults!.option('project')!);
    final config = loadConfig(project);
    final LineExplanation result;
    try {
      result = explainLine(
        projectRoot: project.root,
        file: file,
        line: line,
        adapters: config.adapters,
        redact: redactSecrets,
      );
    } on ExplainException catch (error) {
      throw AtlasException(error.message);
    }
    if (argResults!.flag('json')) {
      context.out.writeln(jsonEncode(result.toJson()));
    } else {
      _print(result);
    }
    return 0;
  }

  /// The `<file:line>` argument.
  (String, int) _place() {
    final rest = argResults!.rest;
    final colon = rest.length == 1 ? rest.single.lastIndexOf(':') : -1;
    final line = colon > 0
        ? int.tryParse(rest.single.substring(colon + 1))
        : null;
    if (line == null) {
      usageException('Pass one place, such as lib/main.dart:12.');
    }
    return (rest.single.substring(0, colon), line);
  }

  void _print(LineExplanation result) {
    final out = context.out;
    out.writeln('${oneLine(result.file)}:${result.line}');
    if (result.calls.isEmpty) out.writeln('No call is written on this line.');
    for (final call in result.calls) {
      out.writeln(oneLine(call.source));
      void row(String label, String? value) {
        if (value != null) out.writeln('  $label: ${oneLine(value)}');
      }

      row('receiver type', call.receiverType);
      final at = call.declaration;
      row('declared at', at == null ? null : '${at.file}:${at.line}');
      row('claimed by', call.category);
      row('adapter', call.adapter);
      row('reason', call.reason);
      row('suggestion', switch (call.suggestion) {
        final name? => 'add "call: $name" to flutter_atlas.yaml',
        null => null,
      });
    }
  }
}
