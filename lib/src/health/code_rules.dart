import 'dart:io';

import 'package:path/path.dart' as p;

import '../atlas.dart';
import 'context.dart';
import 'health.dart';

/// Reports circular import groups (strongly connected components) among Dart
/// files in the project.
class ImportLoopRule extends Rule {
  const ImportLoopRule();

  @override
  String get id => 'import-loop';

  @override
  String get summary => 'Files in the project import each other in a cycle.';

  @override
  Iterable<Finding> run(RuleContext context) {
    final loopSizes = [
      for (final item in asList(context.code['fc'])) ?asInt(item),
    ];
    if (loopSizes.isEmpty) return const [];

    final sampleLoops = [
      for (final item in asList(context.code['fcx'])) asStringList(item),
    ];

    final largest = loopSizes.first;
    final sampleFiles = sampleLoops.isNotEmpty
        ? sampleLoops.first
        : const <String>[];
    final located = [
      for (final file in sampleFiles)
        Evidence(file, _loopImportLine(context, file, sampleFiles)),
    ];
    // Prefer files whose import into the loop could be located.
    final precise = located.where((e) => e.line > 1).toList();
    final evidence = (precise.length > 1 ? precise : located).take(8).toList();
    if (evidence.isEmpty) {
      evidence.add(const Evidence('pubspec.yaml', 1));
    }

    final extra = loopSizes.length > 1
        ? ' ${loopSizes.length - 1} smaller ${loopSizes.length == 2 ? 'loop exists' : 'loops exist'} too.'
        : '';

    // Above max_import_cycles the loops are a broken limit; up to it the
    // finding stays as it is without a limit.
    final limit = context.limits.maxImportCycles;
    final broken = limit != null && loopSizes.length > limit;
    final overLimit = broken
        ? ' ${loopSizes.length} ${loopSizes.length == 1 ? 'loop' : 'loops'}, '
              'over max_import_cycles: $limit.'
        : '';

    return [
      Finding(
        rule: id,
        severity: broken
            ? Severity.bug
            : largest > 20
            ? Severity.risk
            : Severity.note,
        title: '$largest files import each other in a loop',
        detail:
            'A change in one file inside the cycle can ripple across all $largest '
            'files and makes parts harder to reuse independently.$extra$overLimit',
        evidence: dedupeEvidence(evidence),
        fix:
            'Extract shared types into a lower-level file to break the circular imports.',
      ),
    ];
  }

  /// The first import in [file] that leads to another file of the loop.
  int _loopImportLine(RuleContext context, String file, List<String> loop) {
    final lines = [
      for (final other in loop)
        if (other != file) context.findImportLine(file, other),
    ].where((line) => line > 1).toList()..sort();
    return lines.isEmpty ? 1 : lines.first;
  }
}

/// Reports imports that point from a lower architectural layer to a higher one
/// (e.g. `domain` importing `data` or `interface`).
class LayerDirectionRule extends Rule {
  const LayerDirectionRule();

  @override
  String get id => 'layer-direction';

  @override
  String get summary =>
      'An import points from a lower layer (such as domain or data) toward a higher layer (such as interface).';

  /// Folder names that state a layer outright; other layer guesses are ignored.
  static const Map<String, Set<String>> _layerFolders = {
    'domain': {'domain'},
    'data': {'data'},
    'logic': {'logic', 'bloc', 'blocs', 'cubit', 'cubits'},
    'interface': {'ui', 'presentation', 'views', 'view', 'screens', 'pages'},
  };

  @override
  Iterable<Finding> run(RuleContext context) {
    final violations = [
      for (final v in asMapList(context.code['viol']))
        if (_isExplicitViolation(v)) v,
    ];
    final total = violations.length;
    if (total <= 0) return const [];

    final evidence = <Evidence>[];
    final directions = <String>{};
    for (final v in violations.take(12)) {
      final fromFile = asString(v['a']);
      final toFile = asString(v['b']);
      final direction = asString(v['w']);
      if (direction != null && direction.isNotEmpty) {
        directions.add(direction);
      }
      if (fromFile != null && fromFile.isNotEmpty) {
        final line = toFile != null
            ? context.findImportLine(fromFile, toFile)
            : 1;
        evidence.add(Evidence(fromFile, line));
      }
    }
    if (evidence.isEmpty) return const [];

    final dirSummary = directions.isEmpty
        ? ''
        : ' Directions seen: ${directions.take(4).join(', ')}.';

    return [
      Finding(
        rule: id,
        severity: Severity.note,
        title:
            '$total ${total == 1 ? 'import points' : 'imports point'} from a lower layer to a higher one',
        detail:
            'Layers are inferred from folder and file names, so confirm your '
            'intended boundaries first.$dirSummary',
        evidence: dedupeEvidence(evidence),
        fix:
            'Invert or relocate dependencies so domain and data code do not import UI or higher-layer files.',
      ),
    ];
  }

  /// True when both files sit in folders named after the layers of the edge,
  /// e.g. `domain → data` for `lib/domain/x.dart` importing `lib/data/y.dart`.
  bool _isExplicitViolation(Map<String, Object?> violation) {
    final sides = (asString(violation['w']) ?? '').split(' → ');
    if (sides.length != 2) return false;
    return _inLayerFolder(asString(violation['a']), sides[0]) &&
        _inLayerFolder(asString(violation['b']), sides[1]);
  }

  bool _inLayerFolder(String? file, String layer) {
    final folders = _layerFolders[layer.trim()];
    if (file == null || folders == null) return false;
    final directories = file.split('/')..removeLast();
    return directories.any(folders.contains);
  }
}

/// Reports files that are both complex (high decision-point count) and changed
/// frequently over the past year.
class ComplexAndOftenChangedRule extends Rule {
  const ComplexAndOftenChangedRule();

  @override
  String get id => 'complex-and-often-changed';

  @override
  String get summary =>
      'Files that have both high branching complexity and frequent changes over the last year.';

  static const int minChanges = 8;
  static const int minComplexity = 60;

  @override
  Iterable<Finding> run(RuleContext context) {
    final hotspots = findHotspots(context);
    if (hotspots.isEmpty) return const [];

    final evidence = dedupeEvidence([
      for (final file in hotspots.take(10)) Evidence(file.path, 1),
    ]);
    final top = hotspots
        .take(4)
        .map(
          (f) =>
              '${f.shortName} (${f.complexity} decisions, ${f.changes} changes)',
        )
        .join(', ');
    final count = hotspots.length;

    return [
      Finding(
        rule: id,
        severity: Severity.risk,
        title:
            '$count ${count == 1 ? 'file is' : 'files are'} both complex and often changed',
        detail:
            'Files with high branching complexity and frequent edits are the '
            'likeliest places for regressions: $top.',
        evidence: evidence,
        fix:
            'Split the largest hotspots into smaller focused units and add targeted tests around their branches.',
      ),
    ];
  }

  static List<HotspotFile> findHotspots(RuleContext context) {
    final list = <HotspotFile>[];
    for (final file in context.codeFiles) {
      final path = asString(file['f']);
      final changes = asInt(file['ch']) ?? 0;
      final complexity = asInt(file['x']) ?? 0;
      final tested = asBool(file['t']);
      if (path != null &&
          changes >= minChanges &&
          complexity >= minComplexity) {
        list.add(
          HotspotFile(
            path: path,
            changes: changes,
            complexity: complexity,
            tested: tested,
          ),
        );
      }
    }
    list.sort(
      (a, b) => (b.changes * b.complexity).compareTo(a.changes * a.complexity),
    );
    return list;
  }
}

/// A file with high complexity and high change frequency.
class HotspotFile {
  const HotspotFile({
    required this.path,
    required this.changes,
    required this.complexity,
    required this.tested,
  });

  final String path;
  final int changes;
  final int complexity;
  final bool tested;

  String get shortName => path.split('/').last;
}

/// Reports complex, frequently changed files that no test imports directly
/// (only when the project has a test suite).
class HotspotWithoutTestRule extends Rule {
  const HotspotWithoutTestRule();

  @override
  String get id => 'hotspot-without-test';

  @override
  String get summary =>
      'A complex, frequently changed file is not directly imported by any test.';

  @override
  Iterable<Finding> run(RuleContext context) {
    if (!context.hasTests) return const [];

    final untested = ComplexAndOftenChangedRule.findHotspots(
      context,
    ).where((f) => !f.tested).toList();
    if (untested.isEmpty) return const [];

    final evidence = dedupeEvidence([
      for (final file in untested.take(10)) Evidence(file.path, 1),
    ]);
    final names = untested.take(5).map((f) => f.shortName).join(', ');
    final count = untested.length;

    return [
      Finding(
        rule: id,
        severity: Severity.risk,
        title:
            '$count complex, often-changed ${count == 1 ? 'file has' : 'files have'} no direct test',
        detail:
            'No test directly imports $names. Other tests may still exercise '
            'them indirectly, but direct unit or widget tests catch regressions sooner.',
        evidence: evidence,
        fix:
            'Add direct unit or widget tests covering the main branches of these hotspot files.',
      ),
    ];
  }
}

/// Reports projects that have no test files.
class NoTestsRule extends Rule {
  const NoTestsRule();

  @override
  String get id => 'no-tests';

  @override
  String get summary => 'The project has no test files under test/.';

  @override
  Iterable<Finding> run(RuleContext context) {
    // Stay silent if `ntest` is omitted and no project directory is available.
    final ntest = asInt(context.map['ntest']);
    if (ntest == null && !context.hasProjectDir) return const [];
    if (context.hasTests) return const [];

    return const [
      Finding(
        rule: 'no-tests',
        severity: Severity.risk,
        title: 'The project has no test files',
        detail:
            'No *_test.dart files were found in the project, so changes are not '
            'checked automatically for regressions.',
        evidence: [Evidence('pubspec.yaml', 1)],
        fix:
            'Add unit or widget tests under test/ covering core flows and state logic.',
      ),
    ];
  }
}

/// Reports non-dev dependencies declared in `pubspec.yaml` that are never
/// imported anywhere in `lib/`.
class UnusedPackageRule extends Rule {
  const UnusedPackageRule();

  @override
  String get id => 'unused-package';

  @override
  String get summary =>
      'A non-dev package declared in pubspec.yaml is never imported in lib/.';

  /// Packages commonly listed in `dependencies` for bundled assets, fonts,
  /// splash/icon generation, or SDK wiring rather than direct Dart imports.
  static const Set<String> _ignoredPackages = {
    'flutter',
    'flutter_test',
    'flutter_localizations',
    'flutter_driver',
    'integration_test',
    'cupertino_icons',
    'flutter_native_splash',
    'flutter_launcher_icons',
    'icons_launcher',
    'lints',
    'flutter_lints',
  };

  static final RegExp _platformImplementation = RegExp(
    r'^(.+?)_(android|ios|web|macos|windows|linux|darwin|foundation|'
    r'avfoundation|wkwebview)(_\w+)?$',
  );

  /// Packages that only ship native libraries are never imported.
  static bool _isIgnored(String name) =>
      _ignoredPackages.contains(name) ||
      name.endsWith('_flutter_libs') ||
      name.contains('_libs_');

  @override
  Iterable<Finding> run(RuleContext context) {
    final candidates = <String>[];

    if (context.packages.isNotEmpty) {
      for (final pkg in context.packages) {
        if (asBool(pkg['dev'])) continue;
        final name = asString(pkg['n']);
        final impCount = asInt(pkg['imp']) ?? 0;
        if (name == null || impCount > 0 || _isIgnored(name)) {
          continue;
        }
        candidates.add(name);
      }
    } else {
      final deps = asMap(context.pubspecYaml?['dependencies']);
      if (deps == null || context.ir.isEmpty) return const [];
      final imported = <String>{};
      for (final file in context.ir) {
        for (final imp in asStringList(file['imports'])) {
          if (imp.startsWith('package:')) {
            final slash = imp.indexOf('/');
            if (slash > 8) imported.add(imp.substring(8, slash));
          }
        }
      }
      for (final name in deps.keys) {
        if (_isIgnored(name) || imported.contains(name)) continue;
        candidates.add(name);
      }
    }

    final declared = {
      for (final pkg in context.packages) ?asString(pkg['n']),
      ...?asMap(context.pubspecYaml?['dependencies'])?.keys,
    };
    candidates.removeWhere((name) {
      final base = _platformImplementation.firstMatch(name)?.group(1);
      return base != null && declared.contains(base);
    });
    if (candidates.isEmpty) return const [];

    // Also scan every Dart file under `lib/` (the IR skips generated files and
    // does not list exports or conditional imports) and `pubspec.yaml` asset
    // references.
    final usedOtherwise = _packagesUsedOtherwise(context, candidates.toSet());
    final unused = [
      for (final pkg in candidates)
        if (!usedOtherwise.contains(pkg)) pkg,
    ]..sort();

    if (unused.isEmpty) return const [];

    final evidence = dedupeEvidence([
      for (final pkg in unused)
        Evidence(
          'pubspec.yaml',
          context.findPubspecLine(pkg, underSection: 'dependencies'),
        ),
    ]);

    final count = unused.length;
    return [
      Finding(
        rule: id,
        severity: Severity.note,
        title:
            '$count ${count == 1 ? 'package is' : 'packages are'} never imported in lib/',
        detail:
            '${unused.join(', ')} ${count == 1 ? 'is' : 'are'} listed under '
            'dependencies in pubspec.yaml but never imported in lib/.',
        evidence: evidence,
        fix:
            'Remove unused dependencies from pubspec.yaml or move tool-only packages to dev_dependencies.',
      ),
    ];
  }

  Set<String> _packagesUsedOtherwise(
    RuleContext context,
    Set<String> candidates,
  ) {
    final used = <String>{};
    if (!context.hasProjectDir) return used;

    final libDir = Directory(p.join(context.projectRoot, 'lib'));
    if (libDir.existsSync() && !FileSystemEntity.isLinkSync(libDir.path)) {
      try {
        final realRoot = Directory(
          context.projectRoot,
        ).resolveSymbolicLinksSync();
        if (p.isWithin(realRoot, libDir.resolveSymbolicLinksSync())) {
          for (final entity in libDir.listSync(
            recursive: true,
            followLinks: false,
          )) {
            if (entity is! File || !entity.path.endsWith('.dart')) continue;
            final path = p.relative(entity.path, from: context.projectRoot);
            final content =
                context.sources?.content(p.posix.joinAll(p.split(path))) ??
                entity.readAsStringSync();
            for (final pkg in candidates) {
              if (content.contains('package:$pkg/')) {
                used.add(pkg);
              }
            }
          }
        }
      } on FileSystemException {
        // Ignore unreadable files.
      }
    }

    // Check if any candidate is referenced via `packages/<pkg>/` in pubspec.yaml.
    final pubspecContent = context.readFile('pubspec.yaml');
    if (pubspecContent != null) {
      for (final pkg in candidates) {
        if (pubspecContent.contains('packages/$pkg/')) {
          used.add(pkg);
        }
      }
    }

    return used;
  }
}
