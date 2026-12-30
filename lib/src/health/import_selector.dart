/// The `from` and `to` values of `deny_imports`.
library;

import 'dart:io';

import 'package:glob/glob.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'rule_limits.dart';

/// The layers a file can be in.
const Set<String> architectureLayers = {
  'interface',
  'logic',
  'domain',
  'data',
  'shared',
};

const String _areaPrefix = 'area:';
const String _packagePrefix = 'package:';

/// A file of the map, as far as a selector looks at it.
typedef SelectableFile = ({String path, String? area, String? layer});

/// Which files one side of a `deny_imports` entry names: `package:<name>`, a
/// path pattern when the value has `/` or `*`, else `area:<name>` or a layer.
sealed class ImportSelector {
  const ImportSelector(this.value);

  /// Reads [value] as written in the configuration.
  factory ImportSelector.parse(String value) {
    if (value.startsWith(_packagePrefix)) return _PackageSelector(value);
    if (value.startsWith(_areaPrefix)) return _AreaSelector(value);
    if (value.contains('/') || value.contains('*')) {
      try {
        return _PathSelector(value, Glob(value, context: p.posix));
      } on FormatException {
        return _InvalidPattern(value);
      }
    }
    return _LayerSelector(value);
  }

  /// The text of the configuration.
  final String value;

  /// Whether [file], of the package [ownPackage], is one of the named files.
  bool matches(SelectableFile file, [String? ownPackage]);

  /// Whether an import of [uri], which leads to [target] when it is a file of
  /// the project, goes to something named here.
  bool matchesImport(
    String uri,
    SelectableFile? target, [
    String? ownPackage,
  ]) => target != null && matches(target, ownPackage);

  /// Why this can never match in a project with these [areas] and known
  /// [packages], or null.
  String? problem(Set<String> areas, [Set<String> packages = const {}]) => null;
}

class _LayerSelector extends ImportSelector {
  const _LayerSelector(super.value);

  @override
  bool matches(SelectableFile file, [String? ownPackage]) =>
      file.layer == value;

  @override
  String? problem(Set<String> areas, [Set<String> packages = const {}]) =>
      architectureLayers.contains(value)
      ? null
      : '"$value" is not a layer (${architectureLayers.join(', ')}); write '
            '"area:<name>" for an area, or a path pattern';
}

class _AreaSelector extends ImportSelector {
  const _AreaSelector(super.value);

  String get _area => value.substring(_areaPrefix.length);

  @override
  bool matches(SelectableFile file, [String? ownPackage]) => file.area == _area;

  @override
  String? problem(Set<String> areas, [Set<String> packages = const {}]) =>
      areas.contains(_area) ? null : 'the project has no area "$_area"';
}

class _PathSelector extends ImportSelector {
  const _PathSelector(super.value, this._glob);

  final Glob _glob;

  @override
  bool matches(SelectableFile file, [String? ownPackage]) =>
      _glob.matches(file.path);
}

class _InvalidPattern extends ImportSelector {
  const _InvalidPattern(super.value);

  @override
  bool matches(SelectableFile file, [String? ownPackage]) => false;

  @override
  String? problem(Set<String> areas, [Set<String> packages = const {}]) =>
      '"$value" is not a valid file pattern';
}

/// Every file of the package (in `from`), or every import of it (in `to`).
class _PackageSelector extends ImportSelector {
  const _PackageSelector(super.value);

  String get _name => value.substring(_packagePrefix.length);

  @override
  bool matches(SelectableFile file, [String? ownPackage]) =>
      _name == ownPackage;

  @override
  bool matchesImport(
    String uri,
    SelectableFile? target, [
    String? ownPackage,
  ]) => uri.startsWith('$value/');

  @override
  String? problem(Set<String> areas, [Set<String> packages = const {}]) =>
      packages.contains(_name)
      ? null
      : 'the project has no dependency or workspace member "$_name"';
}

/// The names `package:<name>` may use in the project at [projectRoot]: its
/// own, its dependencies and dev_dependencies, and the members of
/// [workspace] (`code.ws`).
Set<String> knownPackages(String projectRoot, {Object? workspace}) {
  Object? pubspec;
  try {
    final file = File(p.join(projectRoot, 'pubspec.yaml'));
    pubspec = loadYaml(file.readAsStringSync());
  } on FileSystemException {
    pubspec = null;
  } on YamlException {
    pubspec = null;
  }
  return {
    if (pubspec is Map) ...[
      if (pubspec['name'] case final String name) name,
      for (final key in const ['dependencies', 'dev_dependencies'])
        if (pubspec[key] case final Map<Object?, Object?> dependencies)
          for (final name in dependencies.keys) '$name',
    ],
    if (workspace case {'members': final List<Object?> members})
      for (final member in members)
        if (member case {'n': final String name}) name,
  };
}

/// One warning per `from` or `to` of [entries] that cannot match anything in a
/// project with these [areas] and known [packages] (see [knownPackages]).
List<String> denyImportWarnings(
  List<DenyImport> entries,
  Set<String> areas, {
  Set<String> packages = const {},
}) => [
  for (var i = 0; i < entries.length; i++)
    for (final (side, value) in [
      ('from', entries[i].from),
      ('to', entries[i].to),
    ])
      if (ImportSelector.parse(value).problem(areas, packages)
          case final problem?)
        'deny_imports[$i].$side: $problem',
];
