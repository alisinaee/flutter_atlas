import 'dart:async';
import 'dart:io';

import '../scan/atlas_exception.dart';
import '../scan/project_finder.dart';
import '../serve/report_server.dart';
import '../serve/report_session.dart';
import '../serve/source_watcher.dart';
import 'cli_context.dart';
import 'output.dart';

const int _defaultPort = 4040;

/// `flutter_atlas serve`
class ServeCommand extends AtlasCommand {
  ServeCommand(super.context) {
    argParser.addOption(
      'port',
      defaultsTo: '$_defaultPort',
      help: 'Port on 127.0.0.1; 0 picks a free one.',
    );
  }

  @override
  String get name => 'serve';

  @override
  String get description =>
      'Show the report on this machine and reload it when the code changes.';

  @override
  Future<int> run() async {
    final port = int.tryParse(argResults!.option('port')!);
    if (port == null || port < 0 || port > 65535) {
      usageException('--port must be a number from 0 to 65535.');
    }
    final project = findProject(pathArgument);
    loadConfig(project);
    final session = ReportSession(project.root);
    final ReportServer server;
    try {
      server = await ReportServer.start(await _page(session), port: port);
    } on SocketException {
      throw AtlasException(
        'Port $port is not available. Pass --port <number> (0 picks one).',
      );
    }
    final watcher = SourceWatcher(project.root, () async {
      try {
        final scans = session.scans;
        server.update(await _page(session));
        context.out.writeln(
          session.scans > scans ? 'Rescanned.' : 'Rendered again.',
        );
      } on Exception catch (error) {
        context.err.writeln('Rescan failed, keeping the last page: $error');
      }
    })..start();
    context.out.writeln('Serving ${server.url} (Ctrl+C stops)');

    await ProcessSignal.sigint.watch().first;
    watcher.stop();
    await server.close();
    return 0;
  }

  /// The next page of [session]; what is wrong with project files is printed.
  Future<String> _page(ReportSession session) async {
    final report = await session.refresh();
    for (final warning in report.warnings) {
      context.err.writeln(oneLine(warning));
    }
    return report.html;
  }
}
