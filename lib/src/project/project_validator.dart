/// Everything that is wrong with a project's `flutter_atlas` setup.
library;

import '../atlas.dart';
import '../health/import_selector.dart';
import '../scan/atlas_config.dart';
import 'custom_views.dart';
import 'project_layer.dart';

/// Where the settings are, relative to the project root.
const String _configFile = 'flutter_atlas.yaml';

/// The problems of the overrides and views of the project at [projectRoot],
/// checked against [atlas], then [configWarnings] (as `AtlasConfig.warnings`),
/// `deny_imports` and `panel` values that name nothing, and adapters that
/// matched no call (`map.adp`).
List<ProjectProblem> validateProject({
  required Atlas atlas,
  required String projectRoot,
  List<String> configWarnings = const [],
  List<DenyImport> denyImports = const [],
  PanelSettings panel = const PanelSettings(),
}) {
  final layer = ProjectLayer.load(projectRoot);
  return [
    ...applyProjectLayer(atlas, layer, projectRoot: projectRoot).problems,
    for (final warning in [
      ...configWarnings,
      ...denyImportWarnings(
        denyImports,
        _areas(atlas),
        packages: knownPackages(projectRoot, workspace: atlas.code['ws']),
      ),
    ])
      ProjectProblem.warning(_configFile, warning),
    ...panelProblems(panel, layer),
    ..._unusedAdapters(atlas.map['adp']),
  ];
}

/// Tabs named by [panel] that are neither a built-in tab nor `custom:<id>` of
/// a view of [layer].
List<ProjectProblem> panelProblems(PanelSettings panel, ProjectLayer layer) {
  final known = {
    ...reportTabs,
    for (final view in layer.views) 'custom:${view.id}',
  };
  return [
    for (final (key, tab) in [
      if (panel.landing case final landing?) ('landing', landing),
      for (final tab in panel.hiddenTabs) ('hidden_tabs', tab),
      for (final tab in panel.order) ('order', tab),
    ])
      if (!known.contains(tab))
        ProjectProblem.warning(
          _configFile,
          '"$tab" is not a tab of the report',
          entry: 'panel.$key',
        ),
  ];
}

/// The areas the files of [atlas] are in.
Set<String> _areas(Atlas atlas) => {
  for (final file in atlas.code['files'] as List<Object?>? ?? const [])
    if (file case {'a': final String area}) area,
};

Iterable<ProjectProblem> _unusedAdapters(Object? adapters) sync* {
  if (adapters is! List) return;
  for (var i = 0; i < adapters.length; i++) {
    final adapter = adapters[i];
    if (adapter is Map && adapter['n'] == 0) {
      yield ProjectProblem.warning(
        _configFile,
        'the ${adapter['k']} adapter "${adapter['call']}" matched no call; '
        'check the spelling',
        entry: 'adp[$i]',
      );
    }
  }
}
