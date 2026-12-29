import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../atlas.dart';
import '../mcp/mcp_server.dart';
import '../scan/atlas_exception.dart';
import '../scan/project_finder.dart';
import '../scan/scan_service.dart';
import 'cli_context.dart';

/// `flutter_atlas mcp`
class McpCommand extends AtlasCommand {
  McpCommand(super.context);

  @override
  String get name => 'mcp';

  @override
  String get description => 'Run the MCP server on standard input and output.';

  @override
  Future<int> run() async {
    final root = p.normalize(p.absolute(pathArgument));
    // Standard output carries the protocol only, so prints go to stderr.
    await runZoned(
      () => runMcpServer(
        projectRoot: root,
        load: () => _loadOrScan(root),
        rescan: () async => _scanAndSave(root),
      ),
      zoneSpecification: ZoneSpecification(
        print: (self, parent, zone, line) => stderr.writeln(line),
      ),
    );
    return 0;
  }

  /// The saved map, or a new scan on first use.
  Atlas _loadOrScan(String root) {
    final saved = Atlas.defaultPath(root);
    if (File(saved).existsSync()) {
      try {
        return Atlas.load(saved);
      } on Object {
        // Old format or damaged file: scan again below.
      }
    }
    return _scanAndSave(root);
  }

  Atlas _scanAndSave(String root) {
    try {
      final project = findProject(root);
      final folder = outputFolder(project, null);
      final atlas = scanProjectSync(project.root);
      atlas.save(p.join(folder, 'atlas.json'));
      return atlas;
    } on AtlasException catch (error) {
      // The server turns a StateError into a tool error the client can read.
      throw StateError(error.message);
    }
  }
}
