import 'dart:io';

import 'package:glob/glob.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../health/health.dart';
import '../health/import_selector.dart';
import '../map/project_adapters.dart';
import 'atlas_exception.dart';
import 'config_sections.dart';

export '../health/rule_limits.dart' show DenyImport;
export '../map/project_adapters.dart';

/// Name of the optional configuration file in the project root.
const String configFileName = 'flutter_atlas.yaml';

/// The largest configuration file that is read.
const int _maxConfigBytes = 256 * 1024;

const Set<String> _knownKeys = {
  'name',
  'exclude',
  'areas',
  'layers',
  'rules',
  ...adapterKeys,
  'deny_imports',
  'max_import_cycles',
  'min_translation_coverage',
  'panel',
};

/// A file pattern and the value it assigns, such as an area name.
class PathOverride {
  PathOverride(this.pattern, this.value) : _glob = _compile(pattern);

  final String pattern;
  final String value;
  final Glob _glob;

  bool matches(String file) => _glob.matches(file);
}

/// The `panel` settings of the report.
class PanelSettings {
  /// Creates panel settings; the defaults change nothing.
  const PanelSettings({
    this.landing,
    this.hiddenTabs = const [],
    this.order = const [],
  });

  /// The tab the report opens on.
  final String? landing;

  /// Tabs left out of the sidebar.
  final List<String> hiddenTabs;

  /// Tab order within the sidebar groups.
  final List<String> order;
}

/// Settings read from `flutter_atlas.yaml`.
///
/// ```yaml
/// name: My app
/// exclude: ['lib/generated/**']
/// areas: {'lib/legacy/**': legacy}
/// layers: {'lib/**_gateway.dart': data}
/// rules: {empty-handler: off}
/// ```
class AtlasConfig {
  AtlasConfig({
    this.name,
    List<String> exclude = const [],
    this.areas = const [],
    this.layers = const [],
    this.disabledRules = const {},
    this.warnings = const [],
    this.adapters = const ProjectAdapters(),
    this.denyImports = const [],
    this.maxImportCycles,
    this.minTranslationCoverage,
    this.panel = const PanelSettings(),
  }) : exclude = [for (final pattern in exclude) PathOverride(pattern, '')];

  /// Display name that replaces the one in `pubspec.yaml`.
  final String? name;

  /// Files left out of the map.
  final List<PathOverride> exclude;

  /// Area overrides; the first matching pattern wins.
  final List<PathOverride> areas;

  /// Layer overrides; the first matching pattern wins.
  final List<PathOverride> layers;

  /// Ids of health rules that are turned off.
  final Set<String> disabledRules;

  /// Problems found in the file that did not stop the scan.
  final List<String> warnings;

  /// Project helpers the scanner is told about.
  final ProjectAdapters adapters;

  /// Imports that are not allowed.
  final List<DenyImport> denyImports;

  /// Limit for the import-loop rule.
  final int? maxImportCycles;

  /// Share of translated texts, in percent, below which it is reported.
  final num? minTranslationCoverage;

  /// Settings of the report.
  final PanelSettings panel;

  bool isExcluded(String file) => exclude.any((entry) => entry.matches(file));

  String? areaOf(String file) => _lookUp(areas, file);

  String? layerOf(String file) => _lookUp(layers, file);

  static String? _lookUp(List<PathOverride> overrides, String file) {
    for (final entry in overrides) {
      if (entry.matches(file)) return entry.value;
    }
    return null;
  }

  /// Reads the configuration of [projectRoot]; defaults when there is no file.
  static AtlasConfig load(String projectRoot) {
    final file = File(p.join(projectRoot, configFileName));
    // A scanned project must not make the scan read a file elsewhere.
    if (FileSystemEntity.isLinkSync(file.path)) {
      throw const AtlasException(
        '$configFileName is a symbolic link. Replace it with a regular file.',
      );
    }
    if (!file.existsSync()) return AtlasConfig();
    try {
      if (file.lengthSync() > _maxConfigBytes) {
        throw const AtlasException(
          '$configFileName is over 256 KB. Make it smaller and run again.',
        );
      }
      return parse(file.readAsStringSync());
    } on YamlException catch (error) {
      throw AtlasException(
        '$configFileName is not valid YAML (${error.message}). '
        'Fix or delete the file, then run again.',
      );
    } on FileSystemException {
      throw const AtlasException(
        '$configFileName could not be read. Check the file and run again.',
      );
    }
  }

  /// Parses the text of a configuration file.
  static AtlasConfig parse(String text) {
    final document = loadYaml(text);
    if (document == null) return AtlasConfig();
    if (document is! Map) {
      throw const AtlasException(
        '$configFileName must contain keys such as "exclude:". '
        'Fix the file and run again.',
      );
    }

    final warnings = <String>[
      for (final key in document.keys)
        if (!_knownKeys.contains(key))
          'Unknown key "$key" in $configFileName is ignored.',
    ];
    final name = document['name'];
    return AtlasConfig(
      name: name is String && name.trim().isNotEmpty ? name.trim() : null,
      exclude: _readExclude(document['exclude'], warnings),
      areas: _readOverrides('areas', document['areas'], warnings),
      layers: _readOverrides(
        'layers',
        document['layers'],
        warnings,
        allowed: architectureLayers,
      ),
      disabledRules: _readDisabledRules(document['rules'], warnings),
      adapters: readAdapters(document, warnings),
      denyImports: readDenyImports(document['deny_imports'], warnings),
      maxImportCycles: readMaxImportCycles(
        document['max_import_cycles'],
        warnings,
      ),
      minTranslationCoverage: readMinTranslationCoverage(
        document['min_translation_coverage'],
        warnings,
      ),
      panel: readPanel(document['panel'], warnings),
      warnings: warnings,
    );
  }

  static List<String> _readExclude(Object? value, List<String> warnings) {
    if (value == null) return const [];
    if (value is! List) {
      warnings.add('"exclude" in $configFileName must be a list; ignored.');
      return const [];
    }
    return [
      for (final item in value)
        if (_isValidPattern('$item', warnings)) '$item',
    ];
  }

  static List<PathOverride> _readOverrides(
    String key,
    Object? value,
    List<String> warnings, {
    Set<String>? allowed,
  }) {
    if (value == null) return const [];
    if (value is! Map) {
      warnings.add(
        '"$key" in $configFileName must map a file pattern to a name; ignored.',
      );
      return const [];
    }
    final result = <PathOverride>[];
    for (final entry in value.entries) {
      final pattern = '${entry.key}';
      final target = '${entry.value}';
      if (allowed != null && !allowed.contains(target)) {
        warnings.add(
          '"$target" in "$key" is not one of ${allowed.join(', ')}; ignored.',
        );
      } else if (_isValidPattern(pattern, warnings)) {
        result.add(PathOverride(pattern, target));
      }
    }
    return result;
  }

  static Set<String> _readDisabledRules(Object? value, List<String> warnings) {
    if (value == null) return const {};
    if (value is! Map) {
      warnings.add('"rules" in $configFileName must be a map; ignored.');
      return const {};
    }
    final known = {for (final rule in defaultRules) rule.id};
    final disabled = <String>{};
    for (final entry in value.entries) {
      final id = '${entry.key}';
      if (!known.contains(id)) {
        warnings.add('Unknown rule "$id" in $configFileName is ignored.');
      } else if (entry.value == false || entry.value == 'off') {
        disabled.add(id);
      }
    }
    return disabled;
  }

  static bool _isValidPattern(String pattern, List<String> warnings) {
    try {
      _compile(pattern);
      return true;
    } on FormatException {
      warnings.add('"$pattern" is not a valid file pattern; ignored.');
      return false;
    }
  }
}

Glob _compile(String pattern) => Glob(pattern, context: p.posix);
