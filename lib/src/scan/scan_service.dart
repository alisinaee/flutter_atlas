import 'dart:io';

import 'package:path/path.dart' as p;

import '../atlas.dart';
import '../code/code_map.dart';
import '../code/workspace_section.dart';
import '../health/health.dart';
import '../ir/ir_extractor.dart';
import '../map/map_builder.dart';
import '../mcp/staleness.dart' show sha256Hex;
import '../texts/text_catalog.dart';
import 'atlas_config.dart';
import 'atlas_exception.dart';
import 'git_info.dart';
import 'parsed_sources.dart';
import 'project_finder.dart';
import 'version.dart';
import 'workspace_finder.dart';

/// Scans the Flutter project at [root].
///
/// Reads files only: the project is never run, built or changed. Without a
/// [config], `flutter_atlas.yaml` in the project is used when present.
Future<Atlas> scanProject(String root, {AtlasConfig? config}) async =>
    scanProjectSync(root, config: config);

/// The same as [scanProject], for callers that cannot wait on a future.
Atlas scanProjectSync(String root, {AtlasConfig? config}) {
  final project = findProject(root);
  final settings = config ?? AtlasConfig.load(project.root);
  if (!Directory(p.join(project.root, 'lib')).existsSync()) {
    throw AtlasException(
      '${project.root} has no lib/ folder, so there is nothing to scan.',
    );
  }

  // Read and parsed once; dropped with this scan.
  final sources = ParsedSources.load(project.root);
  final ir = [
    for (final file in extractIr(project.root, sources: sources))
      if (!settings.isExcluded(file['f']! as String)) file,
  ];
  final git = readGitInfo(project.root);
  final name = settings.name ?? project.name;
  final map = buildMap(
    ir: ir,
    projectRoot: project.root,
    info: ProjectInfo(
      name: name,
      repo: _repositorySlug(git.repositoryUrl),
      description: project.description,
      commit: git.commit ?? '',
    ),
    adapters: settings.adapters,
    sources: sources,
  );
  final code = buildCodeMap(
    ir: ir,
    map: map,
    projectRoot: project.root,
    areaOverride: settings.areaOf,
    layerOverride: settings.layerOf,
    sources: sources,
  );
  code['texts'] = buildTextCatalog(
    projectRoot: project.root,
    files: [for (final file in code['files']! as List) '${(file as Map)['f']}'],
    ir: ir,
    parsed: sources,
  );
  if (findWorkspace(project.root).workspace case final workspace?) {
    code['ws'] = buildWorkspaceSection(
      workspace: workspace,
      packageRoot: project.root,
      files: [
        for (final file in code['files']! as List) '${(file as Map)['f']}',
      ],
      ir: ir,
      sources: sources,
    );
  }
  final findings = runRules(
    RuleContext(
      ir: ir,
      map: map,
      code: code,
      projectRoot: project.root,
      sources: sources,
      limits: RuleLimits(
        denyImports: settings.denyImports,
        maxImportCycles: settings.maxImportCycles,
        minTranslationCoverage: settings.minTranslationCoverage,
      ),
    ),
    disabled: settings.disabledRules,
  );

  return Atlas(
    meta: AtlasMeta(
      name: name,
      package: project.name,
      generatedAt: DateTime.now().toUtc(),
      toolVersion: toolVersion,
      commit: git.commit,
      dirty: git.dirty,
      repositoryUrl: git.repositoryUrl,
      fileHashes: _hashFiles(project.root, [
        'pubspec.yaml',
        configFileName,
        for (final file in ir) file['f']! as String,
      ]),
      unreadFiles: [
        for (final file in sources.unread)
          if (!settings.isExcluded(file.file)) file,
      ],
    ),
    map: map,
    code: code,
    findings: findings,
  );
}

String _repositorySlug(String? url) =>
    url == null ? '' : Uri.parse(url).path.replaceFirst('/', '');

Map<String, String> _hashFiles(String root, List<String> files) {
  final hashes = <String, String>{};
  for (final relative in files) {
    try {
      hashes[relative] = sha256Hex(
        File(p.join(root, relative)).readAsBytesSync(),
      );
    } on FileSystemException {
      // Missing or unreadable: there is nothing to compare against later.
    }
  }
  return hashes;
}
