import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../atlas.dart';
import 'context.dart';
import 'health.dart';
import 'project_files.dart';

/// Reports translation locales that have fewer than 90% of the base language's
/// translation keys, or fewer than `min_translation_coverage`. A broken limit
/// of the configuration is a `bug`.
class TranslationsIncompleteRule extends Rule {
  const TranslationsIncompleteRule();

  @override
  String get id => 'translations-incomplete';

  @override
  String get summary =>
      'One or more translation files cover too few of the base language keys '
      '(90%, or min_translation_coverage).';

  @override
  Iterable<Finding> run(RuleContext context) {
    final i18n = asMap(context.map['i18n']);
    if (i18n == null) return const [];
    final total = asInt(i18n['total']) ?? 0;
    if (total <= 0) return const [];

    final limit = context.limits.minTranslationCoverage;
    final required = limit ?? 90;
    final shown = required % 1 == 0 ? required.toInt() : required;

    final langs = asMapList(i18n['langs']);
    final incomplete = <Map<String, Object?>>[];
    for (final lang in langs) {
      final count = asInt(lang['n']) ?? 0;
      if (count * 100 < total * required) {
        incomplete.add(lang);
      }
    }
    if (incomplete.isEmpty) return const [];

    incomplete.sort(
      (a, b) => (asInt(a['n']) ?? 0).compareTo(asInt(b['n']) ?? 0),
    );

    final codes = [for (final l in incomplete) ?asString(l['c'])];
    final lowest = incomplete.first;
    final lowestCode = asString(lowest['c']) ?? '';
    final share = ((asInt(lowest['n']) ?? 0) / total) * 100;
    // Rounding up could print the very percentage that was missed.
    final lowestPct = limit == null ? share.round() : share.floor();

    final evidence = _findArbEvidence(context, codes);
    final n = incomplete.length;
    final sample = codes.take(8).join(', ');
    final more = codes.length > 8 ? ' and ${codes.length - 8} more' : '';

    return [
      Finding(
        rule: id,
        severity: limit == null ? Severity.note : Severity.bug,
        title:
            '$n ${n == 1 ? 'language has' : 'languages have'} under $shown% of translations',
        detail:
            'Missing keys fall back to the base language for $sample$more '
            '(lowest: $lowestCode at $lowestPct% of $total keys).',
        evidence: evidence,
        fix: 'Add the missing translation keys to the incomplete ARB files.',
      ),
    ];
  }

  List<Evidence> _findArbEvidence(RuleContext context, List<String> codes) {
    final evidence = <Evidence>[];
    if (context.hasProjectDir) {
      final arbDir = _resolveArbDir(context);
      final dir = Directory(p.join(context.projectRoot, arbDir));
      if (dir.existsSync()) {
        final codeSet = codes.toSet();
        try {
          for (final entity in dir.listSync()) {
            if (entity is! File || !entity.path.endsWith('.arb')) continue;
            final baseName = p.basenameWithoutExtension(entity.path);
            final matched = codeSet.any(
              (c) => baseName == c || baseName.endsWith('_$c'),
            );
            if (matched) {
              final rel = normalizeRelPath(
                p.relative(entity.path, from: context.projectRoot),
              );
              evidence.add(Evidence(rel, 1));
            }
          }
        } on FileSystemException {
          // Ignore unreadable directory.
        }
      }
    }
    if (evidence.isNotEmpty) {
      return dedupeEvidence(evidence).take(10).toList();
    }
    if (context.readFile('l10n.yaml') != null) {
      return const [Evidence('l10n.yaml', 1)];
    }
    return const [Evidence('pubspec.yaml', 1)];
  }

  String _resolveArbDir(RuleContext context) {
    final l10nYaml = context.readFile('l10n.yaml');
    if (l10nYaml != null) {
      try {
        final parsed = yamlToDart(loadYaml(l10nYaml));
        final arbDir = asString(asMap(parsed)?['arb-dir']);
        if (arbDir != null && arbDir.isNotEmpty) return arbDir;
      } catch (_) {
        // Fall back to default directory.
      }
    }
    return 'lib/l10n';
  }
}

/// Reports literal asset paths referenced in code that are not covered by any
/// `flutter: assets:` entry in `pubspec.yaml`.
class AssetNotDeclaredRule extends Rule {
  const AssetNotDeclaredRule();

  @override
  String get id => 'asset-not-declared';

  @override
  String get summary =>
      'Code loads a literal asset path that is not declared under flutter: assets: in pubspec.yaml.';

  @override
  Iterable<Finding> run(RuleContext context) {
    final pubspec = context.pubspecYaml;
    if (pubspec == null) return const [];
    final flutterSection = asMap(pubspec['flutter']);
    if (flutterSection == null) return const [];

    final declared = [
      ..._extractDeclaredAssets(flutterSection),
      ..._declaredFonts(flutterSection),
    ];
    final refs = _extractCodeAssetReferences(context);
    if (refs.isEmpty) return const [];

    final undeclaredByPath = <String, List<Evidence>>{};
    for (final ref in refs) {
      if (_isCoveredByDeclared(ref.assetPath, declared)) continue;
      if (context.handlesFailure(ref.evidence.file, ref.evidence.line)) {
        continue;
      }
      (undeclaredByPath[ref.assetPath] ??= []).add(ref.evidence);
    }

    return [
      for (final entry in undeclaredByPath.entries)
        Finding(
          rule: id,
          severity: Severity.bug,
          title: 'Asset "${entry.key}" is not declared in pubspec.yaml',
          detail:
              'Code loads "${entry.key}", but no matching file or parent directory '
              'entry under flutter: assets: in pubspec.yaml includes it, so loading fails at runtime.',
          evidence: dedupeEvidence(entry.value),
          fix:
              'Declare "${entry.key}" (or its direct parent folder) under flutter: assets: in pubspec.yaml.',
        ),
    ];
  }

  bool _isCoveredByDeclared(String assetPath, List<String> declared) {
    final norm = normalizeRelPath(assetPath);
    final parentDir = p.posix.dirname(norm);
    // Resolution-aware paths like `assets/2.0x/foo.png` are also covered by `assets/foo.png` or `assets/`.
    final unscaled = norm.replaceFirst(RegExp(r'/\d+(?:\.\d+)?x/'), '/');
    final unscaledParent = p.posix.dirname(unscaled);

    for (final rawEntry in declared) {
      final entry = normalizeRelPath(rawEntry);
      if (entry == norm || entry == unscaled) return true;
      if (entry.endsWith('/')) {
        final dir = entry.substring(0, entry.length - 1);
        if (parentDir == dir || unscaledParent == dir) return true;
      }
    }
    return false;
  }
}

/// Reports assets declared in `pubspec.yaml` or referenced literally in code
/// that do not exist on disk.
class AssetMissingOnDiskRule extends Rule {
  const AssetMissingOnDiskRule();

  @override
  String get id => 'asset-missing-on-disk';

  @override
  String get summary =>
      'An asset declared in pubspec.yaml or loaded in code does not exist on disk.';

  @override
  Iterable<Finding> run(RuleContext context) {
    if (!context.hasProjectDir) return const [];

    final missingByPath = <String, List<Evidence>>{};

    // 1. Check declared assets and font assets in pubspec.yaml.
    final pubspec = context.pubspecYaml;
    final flutterSection = asMap(pubspec?['flutter']);
    if (flutterSection != null) {
      for (final assetEntry in _extractDeclaredAssets(flutterSection)) {
        final norm = normalizeRelPath(assetEntry);
        if (norm.isEmpty || norm.startsWith('packages/')) continue;
        if (!_existsOnDiskOrVariant(context.projectRoot, norm)) {
          final line = context.findPubspecLine(
            assetEntry,
            underSection: 'flutter',
          );
          (missingByPath[norm] ??= []).add(Evidence('pubspec.yaml', line));
        }
      }

      for (final fontGroup in asMapList(flutterSection['fonts'])) {
        for (final font in asMapList(fontGroup['fonts'])) {
          final fontAsset = asString(font['asset']);
          if (fontAsset == null || fontAsset.isEmpty) continue;
          final norm = normalizeRelPath(fontAsset);
          if (norm.startsWith('packages/')) continue;
          if (!_existsOnDiskOrVariant(context.projectRoot, norm)) {
            final line = context.findPubspecLine(
              fontAsset,
              underSection: 'flutter',
            );
            (missingByPath[norm] ??= []).add(Evidence('pubspec.yaml', line));
          }
        }
      }
    }

    // 2. Check literal asset references in code.
    for (final ref in _extractCodeAssetReferences(context)) {
      if (!_existsOnDiskOrVariant(context.projectRoot, ref.assetPath) &&
          !context.handlesFailure(ref.evidence.file, ref.evidence.line)) {
        (missingByPath[ref.assetPath] ??= []).add(ref.evidence);
      }
    }

    // Ignored files are produced or added by the build.
    missingByPath.removeWhere((path, _) => context.isGitIgnored(path));

    return [
      for (final entry in missingByPath.entries)
        Finding(
          rule: id,
          severity: Severity.risk,
          title: 'Asset "${entry.key}" does not exist on disk',
          detail:
              '"${entry.key}" is referenced in the project, but no matching file '
              'or resolution variant was found under the project root.',
          evidence: dedupeEvidence(entry.value),
          fix:
              'Add the missing asset at "${entry.key}" or remove the stale reference.',
        ),
    ];
  }

  bool _existsOnDiskOrVariant(String projectRoot, String relPath) {
    final full = p.join(projectRoot, relPath);
    if (relPath.endsWith('/')) {
      return Directory(full).existsSync();
    }
    if (File(full).existsSync() || Directory(full).existsSync()) {
      return true;
    }

    // Check Flutter resolution-aware subdirectories like `1.5x/`, `2.0x/`, `3.0x/`.
    final dirPath = p.dirname(full);
    final fileName = p.basename(full);
    final parentDir = Directory(dirPath);
    if (!parentDir.existsSync()) return false;
    try {
      for (final sub in parentDir.listSync()) {
        if (sub is Directory &&
            RegExp(r'^\d+(?:\.\d+)?x$').hasMatch(p.basename(sub.path))) {
          if (File(p.join(sub.path, fileName)).existsSync()) return true;
        }
      }
    } on FileSystemException {
      return false;
    }
    return false;
  }
}

class _AssetRef {
  const _AssetRef(this.assetPath, this.evidence);

  final String assetPath;
  final Evidence evidence;
}

/// Paths listed under `assets:`, including those of deferred components.
List<String> _extractDeclaredAssets(Map<String, Object?> flutterSection) {
  final raw = [
    ...asList(flutterSection['assets']),
    for (final component in asMapList(flutterSection['deferred-components']))
      ...asList(component['assets']),
  ];
  return [
    for (final item in raw)
      if ((item is String ? item : asString(asMap(item)?['path']))?.trim()
          case final path? when path.isNotEmpty)
        path,
  ];
}

/// Font files are bundled too, so code may load them as assets.
List<String> _declaredFonts(Map<String, Object?> flutterSection) => [
  for (final family in asMapList(flutterSection['fonts']))
    for (final font in asMapList(family['fonts']))
      if (asString(font['asset'])?.trim() case final path? when path.isNotEmpty)
        path,
];

const Set<String> _assetLoaderConstructors = {
  'Image.asset',
  'AssetImage',
  'ExactAssetImage',
  'SvgPicture.asset',
  'Lottie.asset',
  'RiveAnimation.asset',
};

const Set<String> _bundleLoadMethods = {
  'load',
  'loadString',
  'loadBuffer',
  'loadStructuredData',
  'loadStructuredBinaryData',
};

List<_AssetRef> _extractCodeAssetReferences(RuleContext context) {
  final refs = <_AssetRef>[];

  void scanOps(
    String filePath,
    String? clsName,
    List<Map<String, Object?>> ops,
  ) {
    for (final op in ops) {
      final name = asString(op['n']) ?? '';
      final target = asString(op['t']) ?? '';
      final line = asInt(op['l']) ?? 1;

      final isAssetCtor =
          _assetLoaderConstructors.contains(name) ||
          (name == 'asset' &&
              (target == 'Image' ||
                  target == 'SvgPicture' ||
                  target == 'Lottie' ||
                  target == 'RiveAnimation'));
      final isBundleLoad =
          _bundleLoadMethods.contains(name) &&
          (target == 'rootBundle' ||
              target.contains('AssetBundle') ||
              target.endsWith('Bundle'));
      if (!isAssetCtor && !isBundleLoad) continue;

      // Skip package-scoped assets (belong to another package's pubspec).
      final namedArgs = asMap(op['na']);
      if (namedArgs != null && namedArgs.containsKey('package')) continue;

      String? assetPath = asString(op['s']);
      if (assetPath != null &&
          (assetPath.contains('{') || assetPath.contains(r'$'))) {
        assetPath = null;
      }
      if (assetPath == null) {
        final posArgs = asStringList(op['pa']);
        if (posArgs.isNotEmpty) {
          assetPath = context.resolveConstString(
            posArgs.first,
            inClass: clsName,
          );
        }
      }
      if (assetPath == null) continue;
      final norm = normalizeRelPath(assetPath);
      if (norm.isEmpty ||
          norm.startsWith('packages/') ||
          norm.startsWith('http://') ||
          norm.startsWith('https://') ||
          !norm.contains('/')) {
        continue;
      }
      refs.add(_AssetRef(norm, Evidence(filePath, line)));
    }
  }

  for (final file in context.ir) {
    final filePath = asString(file['f']) ?? '';
    if (filePath.isEmpty) continue;
    for (final cls in asMapList(file['classes'])) {
      final clsName = asString(cls['n']);
      for (final m in asMapList(cls['m'])) {
        scanOps(filePath, clsName, asMapList(m['ops']));
      }
    }
    for (final fn in asMapList(file['funcs'])) {
      scanOps(filePath, null, asMapList(fn['ops']));
    }
  }

  return refs;
}
