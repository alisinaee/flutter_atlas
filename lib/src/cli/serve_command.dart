import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import '../report/html_report.dart';
import '../scan/atlas_config.dart';
import '../scan/atlas_exception.dart';
import '../scan/project_finder.dart';
import '../scan/scan_service.dart';
import '../serve/report_server.dart';
import '../serve/source_watcher.dart';
import 'cli_context.dart';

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
    final ReportServer server;
    try {
      server = await ReportServer.start(
        await _render(project.root),
        port: port,
      );
    } on SocketException {
      throw AtlasException(
        'Port $port is not available. Pass --port <number> (0 picks one).',
      );
    }
    final watcher = SourceWatcher(project.root, () async {
      try {
        server.update(await _render(project.root));
        context.out.writeln('Rescanned.');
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

  /// Scans in another isolate, so the server keeps answering.
  Future<String> _render(String root) => _renderInBackground(root);
}

// Top level, so the isolate does not capture the command and its streams.
Future<String> _renderInBackground(String root) => Isolate.run(
  () => renderHtml(
    scanProjectSync(root, config: AtlasConfig.load(root)),
    projectRoot: root,
  ),
);
