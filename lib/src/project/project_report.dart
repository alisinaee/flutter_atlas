/// The one way `scan`, `serve` and `render` turn a map into the report page.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

import '../atlas.dart';
import '../mcp/notes_store.dart';
import '../report/html_report.dart';
import '../scan/atlas_config.dart';
import 'project_layer.dart';
import 'project_validator.dart';

/// A rendered report and what was wrong with the files of the project.
class ProjectReport {
  /// Creates a report.
  const ProjectReport(this.html, this.warnings);

  /// The page.
  final String html;

  /// One line each; none of them stopped the page.
  final List<String> warnings;
}

/// Renders [atlas] with the project layer, `panel` settings and notes found
/// below [projectRoot]. The same input gives the same page, byte for byte.
ProjectReport buildProjectReport(
  Atlas atlas, {
  required String projectRoot,
  required AtlasConfig config,
  List<String>? languages,
}) {
  final layer = ProjectLayer.load(projectRoot);
  final view = layer.isEmpty
      ? null
      : applyProjectLayer(atlas, layer, projectRoot: projectRoot);
  final warnings = [
    for (final problem in [
      ...?view?.problems,
      ...panelProblems(config.panel, layer),
    ])
      '$problem',
  ];
  return ProjectReport(
    renderHtml(
      atlas,
      projectRoot: projectRoot,
      languages: languages,
      project: view,
      panel: _panelPayload(config.panel),
      notes: _notes(projectRoot, warnings),
    ),
    warnings,
  );
}

/// Null when the settings change nothing.
Map<String, Object?>? _panelPayload(PanelSettings panel) {
  if (panel.landing == null &&
      panel.hiddenTabs.isEmpty &&
      panel.order.isEmpty) {
    return null;
  }
  return {
    'landing': ?panel.landing,
    'hiddenTabs': panel.hiddenTabs,
    'order': panel.order,
  };
}

/// The notes of the project; a file that cannot be trusted or read is skipped
/// with a warning.
List<Map<String, Object?>> _notes(String projectRoot, List<String> warnings) {
  final store = NotesStore(projectRoot);
  final path = store.notesFilePath;
  List<Map<String, Object?>> skip(String why) {
    warnings.add('warning: .flutter_atlas/notes.json $why; notes are left out');
    return const [];
  }

  // A scanned project must not put a file from elsewhere into the page.
  if (FileSystemEntity.isLinkSync(p.dirname(path)) ||
      FileSystemEntity.isLinkSync(path)) {
    return skip('is behind a symbolic link');
  }
  try {
    final file = File(path);
    if (file.existsSync() && file.lengthSync() > maxNotesFileBytes) {
      return skip('is too large');
    }
    return [for (final note in store.readAll()) note.toJson()];
  } on Object {
    return skip('cannot be read');
  }
}
