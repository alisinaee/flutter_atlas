/// Generates the static GitHub Pages demo site data under `demo/`.
///
/// - Scans four open-source Flutter apps under `.reference/apps/`
/// - Renders self-contained HTML reports with `projectRoot: null` so no local
///   machine paths leak into the published site
/// - Writes `demo/assets/demo-apps.js` with factual counts extracted from each
///   scan (per-category coverage only, never one combined overall percentage)
/// - Compiles `README.md` and `doc/*.md` into `demo/assets/docs-data.js`
/// - Verifies that no `/Users/` path appears inside generated demo artifacts
///
/// Run from the repository root:
/// ```sh
/// dart run tool/build_demo.dart
/// ```
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/flutter_atlas.dart';
import 'package:path/path.dart' as p;

class _DemoAppSpec {
  const _DemoAppSpec({
    required this.slug,
    required this.sourceDir,
    required this.name,
    required this.repoUrl,
    required this.subtitle,
    required this.tags,
    required this.accent,
  });

  final String slug;
  final String sourceDir;
  final String name;
  final String repoUrl;
  final String subtitle;
  final List<String> tags;
  final String accent;
}

class _DocSpec {
  const _DocSpec({
    required this.id,
    required this.group,
    required this.title,
    required this.description,
    required this.sourcePath,
  });

  final String id;
  final String group;
  final String title;
  final String description;
  final String sourcePath;
}

const List<_DemoAppSpec> _apps = [
  _DemoAppSpec(
    slug: 'lichess',
    sourceDir: '.reference/apps/mobile',
    name: 'Lichess Mobile',
    repoUrl: 'https://github.com/lichess-org/mobile',
    subtitle:
        'Production Riverpod + Freezed chess client with REST & WebSocket APIs',
    tags: ['Riverpod', 'Freezed', 'REST + WS', 'i18n'],
    accent: '#8b5cf6',
  ),
  _DemoAppSpec(
    slug: 'shop',
    sourceDir: '.reference/apps/Flutter-TDD-Clean-Architecture-E-Commerce-App',
    name: 'E-Commerce Shop',
    repoUrl:
        'https://github.com/Sameera-Perera/Flutter-TDD-Clean-Architecture-E-Commerce-App',
    subtitle:
        'TDD Clean Architecture storefront built with BLoC and repository layers',
    tags: ['BLoC', 'Clean Arch', 'HTTP', 'Equatable'],
    accent: '#38bdf8',
  ),
  _DemoAppSpec(
    slug: 'hacki',
    sourceDir: '.reference/apps/hacki',
    name: 'Hacki',
    repoUrl: 'https://github.com/Livinglist/Hacki',
    subtitle:
        'Feature-rich Hacker News reader with Cubits, SQLite & offline storage',
    tags: ['Cubit', 'Storage', 'Deep Links', 'i18n'],
    accent: '#34d399',
  ),
  _DemoAppSpec(
    slug: 'wonderous',
    sourceDir: '.reference/apps/flutter-wonderous-app',
    name: 'Wonderous',
    repoUrl: 'https://github.com/gskinnerTeam/flutter-wonderous-app',
    subtitle:
        'gskinner showcase app with rich navigation, animations & localization',
    tags: ['GoRouter', 'L10n', 'Animations', 'UI Rich'],
    accent: '#fbbf24',
  ),
];

const List<_DocSpec> _docs = [
  _DocSpec(
    id: 'overview',
    group: 'Getting Started',
    title: 'Overview & CLI',
    description:
        'Install flutter_atlas, run commands, configure flutter_atlas.yaml, and understand accuracy & privacy.',
    sourcePath: 'README.md',
  ),
  _DocSpec(
    id: 'goals',
    group: 'Architecture & Report',
    title: 'Goals & Design',
    description:
        'Product goals, design principles, evidence rules, and design standards for the interactive HTML report.',
    sourcePath: 'doc/goals.md',
  ),
  _DocSpec(
    id: 'architecture',
    group: 'Architecture & Report',
    title: 'Architecture',
    description: 'The scan pipeline and what each module does.',
    sourcePath: 'doc/architecture.md',
  ),
  _DocSpec(
    id: 'roadmap',
    group: 'Architecture & Report',
    title: 'Enhancement Roadmap',
    description: 'What flutter_atlas does and what is left.',
    sourcePath: 'doc/roadmap.md',
  ),
  _DocSpec(
    id: 'schema',
    group: 'Architecture & Report',
    title: 'Map Schema',
    description:
        'Structure of atlas.json, map stages, screens, API calls, models, storage, and coverage fields.',
    sourcePath: 'doc/schema.md',
  ),
  _DocSpec(
    id: 'workspaces',
    group: 'Architecture & Report',
    title: 'Workspaces',
    description:
        'Scanning multi-package pub workspace and Melos repositories, code.ws edges, and package deny_imports.',
    sourcePath: 'doc/workspaces.md',
  ),
  _DocSpec(
    id: 'rules',
    group: 'Verification & AI',
    title: 'Health Rules',
    description:
        'Static rules for likely bugs, risks, and notes — plus baseline diffing and CI exit codes.',
    sourcePath: 'doc/rules.md',
  ),
  _DocSpec(
    id: 'ai-setup',
    group: 'Verification & AI',
    title: 'AI & MCP Setup',
    description:
        'Connect flutter_atlas MCP server to Claude Code, Cursor, Codex, Antigravity, Copilot, Gemini CLI & OpenCode.',
    sourcePath: 'doc/ai-setup.md',
  ),
];

void main() {
  final rootDir = Directory.current.path;
  final demoDir = p.join(rootDir, 'demo');
  final assetsDir = p.join(demoDir, 'assets');
  Directory(assetsDir).createSync(recursive: true);

  final appEntries = <Map<String, Object?>>[];
  final generatedFiles = <String>[];

  for (final spec in _apps) {
    final appPath = p.join(rootDir, spec.sourceDir);
    if (!Directory(appPath).existsSync()) {
      stderr.writeln('ERROR: Reference app not found: $appPath');
      exitCode = 1;
      return;
    }

    stdout.writeln('Scanning ${spec.name} (${spec.sourceDir})...');
    final atlas = scanProjectSync(appPath);

    final reportDir = p.join(demoDir, 'reports', spec.slug);
    Directory(reportDir).createSync(recursive: true);
    final reportFile = p.join(reportDir, 'index.html');
    final html = renderHtml(atlas); // projectRoot intentionally omitted
    File(reportFile).writeAsStringSync(html);
    generatedFiles.add(reportFile);

    final sizeKb = (html.length / 1024).round();
    final stats = _extractStats(atlas);
    final shortCommit = _shortCommit(atlas.meta.commit);
    final repoUrl = _safeHttpsUrl(atlas.meta.repositoryUrl) ?? spec.repoUrl;

    stdout.writeln(
      '  -> demo/reports/${spec.slug}/index.html ($sizeKb KB, '
      '${stats['files']} files, ${stats['screens']} screens, '
      '${stats['apis']} APIs, ${stats['models']} models, '
      '${stats['texts']} texts, ${stats['findings']} findings)',
    );

    appEntries.add({
      'slug': spec.slug,
      'name': spec.name,
      'package': atlas.meta.package,
      'repoUrl': repoUrl,
      'commit': shortCommit,
      'subtitle': spec.subtitle,
      'tags': spec.tags,
      'accent': spec.accent,
      'reportUrl': './reports/${spec.slug}/index.html',
      'sizeKb': sizeKb,
      'stats': stats,
      'coverage': _extractCoverage(atlas.map),
    });
  }

  final appsJsPath = p.join(assetsDir, 'demo-apps.js');
  final appsJs =
      '// Generated by tool/build_demo.dart — do not edit by hand.\n'
      'window.ATLAS_DEMO_APPS = ${const JsonEncoder.withIndent('  ').convert(appEntries)};\n';
  File(appsJsPath).writeAsStringSync(appsJs);
  generatedFiles.add(appsJsPath);

  final docEntries = <Map<String, Object?>>[];
  for (final doc in _docs) {
    final file = File(p.join(rootDir, doc.sourcePath));
    if (!file.existsSync()) {
      stderr.writeln('ERROR: Documentation file not found: ${file.path}');
      exitCode = 1;
      return;
    }
    docEntries.add({
      'id': doc.id,
      'group': doc.group,
      'title': doc.title,
      'description': doc.description,
      'sourcePath': doc.sourcePath,
      'markdown': file.readAsStringSync(),
    });
  }

  final docsJsPath = p.join(assetsDir, 'docs-data.js');
  final docsJs =
      '// Generated by tool/build_demo.dart — do not edit by hand.\n'
      'window.ATLAS_DOCS = ${const JsonEncoder.withIndent('  ').convert(docEntries)};\n';
  File(docsJsPath).writeAsStringSync(docsJs);
  generatedFiles.add(docsJsPath);

  final nojekyllPath = p.join(demoDir, '.nojekyll');
  File(nojekyllPath).writeAsStringSync('');

  _copyReadmeAssets(
    p.join(rootDir, 'doc', 'assets'),
    p.join(assetsDir, 'readme'),
  );

  _verifyNoLocalPaths(generatedFiles);
  stdout.writeln(
    'Done. Generated ${appEntries.length} reports and ${docEntries.length} doc pages.',
  );
}

void _copyReadmeAssets(String fromDir, String toDir) {
  final source = Directory(fromDir);
  if (!source.existsSync()) return;
  for (final entity in source.listSync(recursive: true, followLinks: false)) {
    if (entity is! File) continue;
    final rel = p.relative(entity.path, from: fromDir);
    final dest = File(p.join(toDir, rel));
    dest.parent.createSync(recursive: true);
    entity.copySync(dest.path);
  }
}

Map<String, int> _extractStats(Atlas atlas) {
  final map = atlas.map;
  final code = atlas.code;
  final files =
      (code['files'] as List?)?.length ?? (map['nfiles'] as int? ?? 0);
  final screens = (map['screens'] as List?)?.length ?? 0;
  final edges = (map['edges'] as List?)?.length ?? 0;
  final apis = (map['api'] as List?)?.length ?? 0;
  final models =
      (map['nmodel'] as int?) ?? ((map['models'] as List?)?.length ?? 0);
  final textsCatalog = code['texts'] as Map?;
  final l10nKeys = (textsCatalog?['keys'] as List?)?.length ?? 0;
  final fixedTexts = (textsCatalog?['fixed'] as List?)?.length ?? 0;
  final texts = textsCatalog != null
      ? l10nKeys + fixedTexts
      : (map['nhard'] as int? ?? 0);
  final storage = (map['store'] as List?)?.length ?? 0;
  final state = (map['logic'] as List?)?.length ?? 0;
  final packages = (map['pk'] as List?)?.length ?? 0;
  final findings = atlas.findings.length;
  final bugs = atlas.findings.where((f) => f.severity == Severity.bug).length;
  final risks = atlas.findings.where((f) => f.severity == Severity.risk).length;

  return {
    'files': files,
    'screens': screens,
    'routes': edges,
    'apis': apis,
    'models': models,
    'texts': texts,
    'storage': storage,
    'state': state,
    'packages': packages,
    'findings': findings,
    'bugs': bugs,
    'risks': risks,
  };
}

List<Map<String, Object>> _extractCoverage(Map<String, Object?> map) {
  final cov = map['cov'];
  if (cov is! Map) return const [];

  final categories = <({String key, String label})>[
    (key: 'files', label: 'Files'),
    (key: 'routes', label: 'Routes'),
    (key: 'api', label: 'API URLs'),
    (key: 'trig', label: 'Actions'),
  ];

  final out = <Map<String, Object>>[];
  for (final cat in categories) {
    final pair = cov[cat.key];
    if (pair is List && pair.length == 2) {
      final total = pair[0] is int ? pair[0] as int : 0;
      final resolved = pair[1] is int ? pair[1] as int : 0;
      if (total > 0) {
        out.add({'label': cat.label, 'resolved': resolved, 'total': total});
      }
    }
  }
  return out;
}

String? _safeHttpsUrl(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || uri.scheme.toLowerCase() != 'https' || uri.host.isEmpty) {
    return null;
  }
  return uri.toString().replaceAll(RegExp(r'\.git$', caseSensitive: false), '');
}

String? _shortCommit(String? commit) {
  if (commit == null || commit.isEmpty) return null;
  return commit.length > 7 ? commit.substring(0, 7) : commit;
}

void _verifyNoLocalPaths(List<String> paths) {
  final leaks = <String>[];
  for (final filePath in paths) {
    final content = File(filePath).readAsStringSync();
    if (content.contains('/Users/')) {
      leaks.add(filePath);
    }
  }
  if (leaks.isNotEmpty) {
    stderr.writeln('ERROR: Local /Users/ path leaked into:');
    for (final leak in leaks) {
      stderr.writeln('  - $leak');
    }
    exit(1);
  }
}
