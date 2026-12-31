/// Public entry point for the project-map stage (`<app>.map.json`).
library;

import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart' show AstNode;
import 'package:path/path.dart' as p;

import '../scan/parsed_sources.dart';
import '../types/analysis.dart';
import 'actions.dart';
import 'adapter_match.dart';
import 'api_calls.dart';
import 'api_uses.dart';
import 'coverage.dart';
import 'findings.dart';
import 'hooks_state.dart';
import 'ir_types.dart';
import 'map_serializer.dart';
import 'json_names.dart';
import 'models.dart';
import 'overlays.dart';
import 'packages.dart';
import 'platforms.dart';
import 'reactions.dart';
import 'redux_state.dart';
import 'screens_nav.dart';
import 'signals_state.dart';
import 'state_holders.dart';
import 'state_source.dart';
import 'storage.dart';
import 'symbol_index.dart';
import 'translations.dart';
import 'wireframes.dart';

/// Project metadata supplied by the caller for the map header.
class ProjectInfo {
  /// Creates project metadata for [buildMap].
  const ProjectInfo({
    required this.name,
    required this.repo,
    required this.description,
    this.commit,
  });

  /// Human-readable application display name.
  final String name;

  /// Repository slug or URL (e.g. `owner/repo`).
  final String repo;

  /// Short description of the application.
  final String description;

  /// HEAD commit when the caller has already asked git (empty when there is
  /// none). Null makes [buildMap] ask.
  final String? commit;
}

/// Builds the complete project map JSON structure from per-file [ir], the
/// scanned [projectRoot], and caller-supplied [info]. Pass [sources] of the
/// same project to reuse its parses.
Map<String, Object?> buildMap({
  required List<Map<String, Object?>> ir,
  required String projectRoot,
  required ProjectInfo info,
  ProjectAdapters adapters = const ProjectAdapters(),
  ParsedSources? sources,
}) {
  final files = parseIrFiles(ir);
  final index = SymbolIndex.build(files);
  final providers = extractProviders(index);

  final parsed = sources ?? ParsedSources.load(projectRoot);
  final analysis = Analysis.load(projectRoot, sources: parsed);
  final matcher = AdapterMatcher(analysis, adapters);
  final apiSites = <AstNode, ApiSiteKey>{};
  final apiCalls = extractApiCalls(
    index,
    analysis,
    adapters: matcher,
    sites: apiSites,
  );
  final storageOps = extractStorageOps(index, analysis, adapters: matcher);
  final holders = {
    for (final cls in analysis.project.allClasses)
      if (holderKind(analysis.project, cls, adapters.states) != null) cls.id,
  };
  final stateSources = <StateSource>[
    SignalsSource(analysis, holders),
    HooksSource(analysis),
    ReduxSource(analysis),
  ];
  final actions = findActions(analysis, holders, stateSources);
  final state = analyzeState(
    analysis: analysis,
    actions: actions,
    index: index,
    providers: providers,
    apiCalls: apiCalls,
    storageOps: storageOps,
    stateBases: adapters.states,
    sources: stateSources,
  );

  final apiUses = findApiUses(
    index: index,
    analysis: analysis,
    sites: apiSites,
    holders: {...holders, ...state.logicHolders.keys},
  );

  final sourceByFile = _readSourceFiles(projectRoot, files, parsed);

  final navigation = analyzeNavigation(
    index: index,
    analysis: analysis,
    actions: actions,
    adapters: matcher,
  );

  final overlays = analyzeOverlays(
    index: index,
    analysis: analysis,
    pushHelpers: navigation.pushHelpers,
    widgetOwners: navigation.widgetOwners,
    popups: navigation.popups,
  );

  final translations = analyzeTranslations(
    rawIr: ir,
    analysis: analysis,
    index: index,
    sourceByFile: sourceByFile,
    projectRoot: projectRoot,
  );

  final reactions = extractStateReactions(index);

  final platforms = analyzePlatforms(
    index: index,
    sourceByFile: sourceByFile,
    projectRoot: projectRoot,
  );

  final packages = analyzePackages(files: files, projectRoot: projectRoot);

  final apiRefTypes = <String>{
    for (final call in apiCalls.values) ...[
      if (call.requestType != null) SymbolIndex.baseType(call.requestType),
      if (call.responseType != null) SymbolIndex.baseType(call.responseType),
    ],
  };

  final naming = JsonNaming(analysis, buildFieldRename(projectRoot));
  final models = [
    for (final model in extractDataModels(
      index: index,
      sourceByFile: sourceByFile,
      apiReferencedTypes: apiRefTypes,
    ))
      model.withJsonNames(naming),
  ];

  final findings = evaluateFindings(
    index: index,
    navigation: navigation,
    triggers: state.triggers,
    apiCalls: apiCalls,
    platforms: platforms,
    packages: packages,
    translations: translations,
  );

  final screenSummaries = _buildScreenSummaries(
    index: index,
    navigation: navigation,
    state: state,
    overlays: overlays,
    translations: translations,
    sourceByFile: sourceByFile,
  );

  final selectedTriggers = _selectAndAssignTriggers(
    triggers: state.triggers,
    widgetOwners: navigation.widgetOwners,
  );

  final coverage = computeCoverage(
    index: index,
    navigation: navigation,
    apiCalls: apiCalls,
    triggers: state.triggers,
  );

  final logicKindCounts = _countBy(state.logicHolders.values, (l) => l.kind);
  final providerKindCounts = _countBy(state.providers.values, (p) => p.kind);

  final totalLines = files.fold<int>(0, (sum, f) => sum + f.lines);
  final testCount = _countTestFiles(projectRoot);
  final commit =
      info.commit ?? _gitOutput(projectRoot, const ['rev-parse', 'HEAD']);
  final date = _gitOutput(projectRoot, const ['log', '-1', '--format=%cs']);

  final data = ProjectMapData(
    name: info.name,
    repo: info.repo,
    description: info.description,
    commit: commit,
    date: date,
    lines: totalLines,
    fileCount: files.length,
    classCount: index.realClassCount,
    widgetCount: index.widgets.length,
    testCount: testCount,
    screens: screenSummaries,
    edges: navigation.edges,
    unresolved: navigation.unresolved,
    overlayCount: overlays.allOverlays.length,
    overlays: overlays.allOverlays,
    logicHolders: state.logicHolders.values.toList(),
    logicKindCounts: logicKindCounts,
    providerKindCounts: providerKindCounts,
    selectedTriggers: selectedTriggers,
    totalTriggerCount: state.triggers.length,
    reactions: reactions,
    observerCount: state.observers.length,
    apiCalls: apiCalls.values.toList(),
    apiUses: {
      for (final MapEntry(:key, :value) in apiUses.entries)
        apiCalls[key]!: value,
    },
    storageOps: storageOps,
    models: models,
    totalModelCount: models.length,
    i18n: translations.i18n,
    hardcodedTexts: translations.hardcodedTexts,
    platforms: platforms,
    packages: packages,
    findings: findings,
    coverage: coverage,
    externalNavs: navigation.externalNavs,
    selfNavs: navigation.selfNavs,
    hubs: navigation.hubs,
    adapterUsage: matcher.usage(),
  );

  return serializeProjectMap(data);
}

List<ScreenSummary> _buildScreenSummaries({
  required SymbolIndex index,
  required NavigationAnalysis navigation,
  required StateAnalysis state,
  required OverlayAnalysis overlays,
  required TranslationAnalysis translations,
  required Map<String, String> sourceByFile,
}) {
  final screenIds = navigation.screens.keys.toSet();
  final summaries = <ScreenSummary>[];

  for (final entry in navigation.screens.entries) {
    final screenId = entry.key;
    final screen = entry.value;
    final screenCls = index.classes[screenId]!;
    final ws = navigation.screenWidgets[screenId] ?? <String>{screenId};

    final screenObservers = [
      for (final r in state.observers)
        if (ws.contains(r.widget)) r,
    ];
    final screenTriggers = [
      for (final t in state.triggers)
        if (ws.contains(t.widget)) t,
    ];

    final apis = <String>[];
    for (final t in screenTriggers) {
      apis.addAll(collectTraceApis(t.trace));
    }
    final logicSet = <String>{
      for (final t in screenTriggers) t.targetLogic,
      for (final r in screenObservers)
        if (state.logicHolders.containsKey(r.target)) r.target,
    };
    for (final r in screenObservers) {
      if (state.providerTraces.containsKey(r.target)) {
        apis.addAll(collectTraceApis(state.providerTraces[r.target]));
        logicSet.add(r.target);
      }
    }

    final screenFiles = <String>{
      for (final w in ws)
        if (index.classes[w] != null) index.classes[w]!.file,
    };
    final locKeys = {
      ...findLocalizationKeys(
        screenFiles,
        sourceByFile,
        translations.localizationKeyPattern,
      ),
      for (final use in translations.packageUses)
        if (screenFiles.contains(use.file)) use.key,
    }.toList()..sort();

    final parts = (ws.difference({screenId})).toList()..sort();
    final sortedLogic = logicSet.toList()..sort();
    final uniqueApis = {...apis}.toList();
    final hardcodedCount = translations.hardcodedTexts
        .where((h) => ws.contains(h.owner))
        .length;
    final screenOverlays = [
      for (final o in overlays.widgetOverlays)
        if (ws.contains(o.widget) ||
            (navigation.screenHolders[screenId]?.contains(o.widget) ?? false))
          o,
    ];

    summaries.add(
      ScreenSummary(
        id: screenId,
        route: screen.route,
        kind: screen.kind,
        argumentType: screen.argumentType,
        file: screenCls.file,
        line: screenCls.line,
        wireframe: buildWireframe(
          index: index,
          screenIds: screenIds,
          screenWidget: screenId,
        ),
        parts: takeList(parts, 30),
        partCount: ws.length - 1,
        logic: sortedLogic,
        apis: uniqueApis,
        keyCount: locKeys.length,
        sampleKeys: takeList(locKeys, 6),
        hardcodedCount: hardcodedCount,
        overlays: takeList(screenOverlays, 10),
        messages: _screenMessages(overlays.allOverlays, {
          ...ws,
          // A state holder of this screen alone speaks for it.
          for (final holder
              in navigation.screenHolders[screenId] ?? const <String>{})
            if (navigation.screenHolders.values
                    .where((held) => held.contains(holder))
                    .length ==
                1)
              holder,
        }),
        steps: navigation.steps[screenId],
      ),
    );
  }

  return summaries;
}

/// The messages written in [owners]: their own, and those they word for a
/// message helper.
List<ScreenMessage> _screenMessages(
  List<OverlayCall> overlays,
  Set<String> owners,
) {
  final messages = <(String, int), ScreenMessage>{};
  for (final overlay in overlays) {
    if (overlay.kind != 'message') continue;
    if (overlay.by.isEmpty && owners.contains(overlay.owner)) {
      messages[(overlay.file, overlay.line)] = (
        text: overlay.text,
        file: overlay.file,
        line: overlay.line,
      );
    }
    for (final use in overlay.by) {
      if (!owners.contains(use.owner)) continue;
      messages[(use.file, use.line)] = (
        text: use.text,
        file: use.file,
        line: use.line,
      );
    }
  }
  return messages.values.toList();
}

List<UiTrigger> _selectAndAssignTriggers({
  required List<UiTrigger> triggers,
  required Map<String, List<String>> widgetOwners,
}) {
  for (final t in triggers) {
    final owners = widgetOwners[t.widget];
    if (owners != null && owners.isNotEmpty) {
      t.screen = owners.first;
    } else {
      t.screen = t.widget.endsWith('App') ? 'App start' : t.widget;
    }
  }

  final selected = triggers;

  // Strip ambiguous labels when two distinct control instances in the same
  // widget picked up the same text label for different target methods.
  // Multiple actions dispatched inside the same button/callback instance keep
  // their label.
  final methodsByWidgetLabel = <(String, String?), Set<String?>>{};
  final sitesByWidgetLabel = <(String, String?), Set<int?>>{};
  for (final t in selected) {
    if (nonEmpty(t.label) == null) continue;
    final key = (stripPrivateSuffix(t.widget), t.label);
    methodsByWidgetLabel.putIfAbsent(key, () => <String?>{}).add(t.method);
    sitesByWidgetLabel.putIfAbsent(key, () => <int?>{}).add(t.labelOwnerLine);
  }
  for (final t in selected) {
    if (nonEmpty(t.label) == null) continue;
    final key = (stripPrivateSuffix(t.widget), t.label);
    if ((methodsByWidgetLabel[key]?.length ?? 0) > 1 &&
        (sitesByWidgetLabel[key]?.length ?? 0) > 1) {
      t.label = null;
    }
  }

  return selected;
}

Map<String, String> _readSourceFiles(
  String projectRoot,
  List<IrFile> files,
  ParsedSources sources,
) {
  final result = <String, String>{};
  for (final f in files) {
    final known = sources.content(f.file);
    if (known != null) {
      result[f.file] = known;
      continue;
    }
    final file = File(p.join(projectRoot, f.file));
    if (!file.existsSync()) {
      result[f.file] = '';
      continue;
    }
    try {
      result[f.file] = file.readAsStringSync();
    } catch (_) {
      result[f.file] = String.fromCharCodes(file.readAsBytesSync());
    }
  }
  return result;
}

Map<String, int> _countBy<T>(Iterable<T> items, String Function(T) keyOf) {
  final counts = <String, int>{};
  for (final item in items) {
    final k = keyOf(item);
    counts[k] = (counts[k] ?? 0) + 1;
  }
  return counts;
}

int _countTestFiles(String projectRoot) {
  final testDir = Directory(p.join(projectRoot, 'test'));
  if (!testDir.existsSync()) return 0;
  return testDir
      .listSync(recursive: true, followLinks: false)
      .whereType<File>()
      .where((f) => f.path.endsWith('_test.dart'))
      .length;
}

String _gitOutput(String projectRoot, List<String> args) {
  try {
    // The project's own git config must not be able to run anything.
    final result = Process.runSync(
      'git',
      [
        '-C',
        projectRoot,
        '-c',
        'core.fsmonitor=false',
        '-c',
        'core.hooksPath=/dev/null',
        '-c',
        'log.showSignature=false',
        '--no-pager',
        ...args,
      ],
      runInShell: false,
      environment: const {'GIT_OPTIONAL_LOCKS': '0'},
    );
    if (result.exitCode != 0) return '';
    return result.stdout.toString().trim();
  } catch (_) {
    return '';
  }
}
