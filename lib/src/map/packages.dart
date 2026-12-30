/// Parses `pubspec.yaml` dependencies, resolves locked versions from
/// `pubspec.lock`, counts `package:` imports across IR files, and categorizes
/// each package.
library;

import 'dart:io';

import 'package:path/path.dart' as p;

import 'ir_types.dart';

/// A dependency declared in `pubspec.yaml`.
class PackageEntry {
  const PackageEntry({
    required this.name,
    required this.version,
    required this.isDev,
    required this.importCount,
    required this.category,
  });

  final String name;
  final String version;
  final bool isDev;
  final int importCount;
  final String category;
}

/// Extracts dependencies and dev_dependencies with lockfile versions, import
/// counts, and functional categories.
List<PackageEntry> analyzePackages({
  required List<IrFile> files,
  required String projectRoot,
}) {
  final pubspec = _readNormalized(p.join(projectRoot, 'pubspec.yaml'));
  final lockfile = _readNormalized(p.join(projectRoot, 'pubspec.lock'));

  final importCounts = <String, int>{};
  for (final file in files) {
    final uniqueImports = file.imports.toSet();
    for (final imp in uniqueImports) {
      if (!imp.startsWith('package:')) continue;
      final match = _packageImportPattern.firstMatch(imp);
      if (match != null) {
        final pkg = match.group(1)!;
        importCounts[pkg] = (importCounts[pkg] ?? 0) + 1;
      }
    }
  }

  final deps = [
    for (final name in _extractSection(pubspec, 'dependencies')) (false, name),
    for (final name in _extractSection(pubspec, 'dev_dependencies'))
      (true, name),
  ];

  final result = <PackageEntry>[];
  for (final (isDev, name) in deps) {
    if (_sdkPackages.contains(name)) continue;
    final versionPattern = RegExp(
      '^  ${RegExp.escape(name)}:\\n(?:    .*\\n)*?    version: "([^"]+)"',
      multiLine: true,
    );
    final version = versionPattern.firstMatch(lockfile)?.group(1) ?? '?';
    final category = isDev ? 'Tools' : _categorize(name);
    result.add(
      PackageEntry(
        name: name,
        version: version,
        isDev: isDev,
        importCount: importCounts[name] ?? 0,
        category: category,
      ),
    );
  }

  return result;
}

List<String> _extractSection(String pubspec, String sectionName) {
  final sectionPattern = RegExp(
    '^$sectionName:\\n((?:[ \\t#].*\\n|\\n)*)',
    multiLine: true,
  );
  final match = sectionPattern.firstMatch(pubspec);
  if (match == null) return const [];
  final body = match.group(1)!;
  return [for (final m in _depNamePattern.allMatches(body)) m.group(1)!];
}

String _categorize(String name) {
  for (final (category, pattern) in _categoryPatterns) {
    if (pattern.hasMatch(name)) return category;
  }
  return 'UI & other';
}

String _readNormalized(String filePath) {
  final file = File(filePath);
  if (!file.existsSync()) return '';
  try {
    return file.readAsStringSync().replaceAll('\r\n', '\n');
  } catch (_) {
    return String.fromCharCodes(
      file.readAsBytesSync(),
    ).replaceAll('\r\n', '\n');
  }
}

const Set<String> _sdkPackages = {
  'flutter',
  'flutter_test',
  'flutter_localizations',
  'flutter_driver',
  'integration_test',
};

final RegExp _packageImportPattern = RegExp(r'^package:(\w+)');
final RegExp _depNamePattern = RegExp(r'^  ([a-z_0-9]+):', multiLine: true);

final List<(String, RegExp)> _categoryPatterns = [
  (
    'State & DI',
    RegExp(r'bloc|riverpod|provider|get_it|equatable|freezed|injectable|mobx'),
  ),
  (
    'Network',
    RegExp(
      r'http|dio|socket|connect|app_links|internet|unsplash|oauth|appauth',
    ),
  ),
  (
    'Storage',
    RegExp(r'shared_pref|secure_storage|sqflite|hive|path|drift|file_'),
  ),
  ('Navigation', RegExp(r'router|route')),
  ('Languages', RegExp(r'intl|locali|l10n|timeago')),
  ('Firebase & telemetry', RegExp(r'firebase|sentry|crash|logging|logger')),
  (
    'Device & platform',
    RegExp(
      r'device|package_info|url_launcher|share|webview|image_picker|notif|quick|widget|app_sett|wakelock|vibration|displaymode|window|maps|sound|ffi|jni|objective',
    ),
  ),
  (
    'Tools',
    RegExp(
      r'lint|build_runner|mock|test|icons_launcher|native_splash|json|validator|generator|preview',
    ),
  ),
];
