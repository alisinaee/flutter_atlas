/// The page `serve` shows, scanned again only when a scan could differ.
library;

import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../atlas.dart';
import '../project/project_report.dart';
import '../scan/atlas_config.dart';
import '../scan/scan_service.dart';
import 'source_watcher.dart';

/// Renders the report of one project again and again, keeping the last map.
class ReportSession {
  /// Creates a session for the project at [root].
  ReportSession(this.root);

  /// The project folder.
  final String root;

  Atlas? _atlas;
  String? _scanned;

  /// How many scans were run.
  int scans = 0;

  /// The current page. Changes to overrides, views, notes and `panel` settings
  /// only render again; changes to sources or other settings scan first.
  Future<ProjectReport> refresh() async {
    final config = AtlasConfig.load(root);
    final inputs = '${sourceFingerprint(root)}\n${_scanSettings()}';
    var atlas = _atlas;
    if (atlas == null || inputs != _scanned) {
      atlas = _atlas = await _scanInBackground(root);
      _scanned = inputs;
      scans++;
    }
    return buildProjectReport(atlas, projectRoot: root, config: config);
  }

  /// The settings a scan depends on: all but `panel`. Call only after
  /// [AtlasConfig.load] accepted the file.
  String _scanSettings() {
    final file = File(p.join(root, configFileName));
    final document = file.existsSync()
        ? loadYaml(file.readAsStringSync())
        : null;
    return '${document is Map ? (Map.of(document)..remove('panel')) : {}}';
  }
}

// Top level, so the isolate captures nothing but the path.
Future<Atlas> _scanInBackground(String root) =>
    Isolate.run(() => scanProjectSync(root));
