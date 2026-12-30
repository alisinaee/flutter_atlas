import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../atlas.dart';
import '../scan/parsed_sources.dart';
import 'rule_limits.dart';

/// Shared read-only inputs and lazily built indexes passed to each health rule.
class RuleContext {
  RuleContext({
    required this.ir,
    required this.map,
    required this.code,
    required this.projectRoot,
    this.pubCacheDir,
    this.sources,
    this.limits = const RuleLimits(),
  });

  /// Per-file IR records produced by the IR stage.
  final List<Map<String, Object?>> ir;

  /// Project map produced by the map stage.
  final Map<String, Object?> map;

  /// Code structure and metrics produced by the code stage.
  final Map<String, Object?> code;

  /// Absolute or relative path to the scanned Flutter project root.
  final String projectRoot;

  /// Optional override for the local pub cache directory (mainly for tests).
  final String? pubCacheDir;

  /// Already parsed files of [projectRoot]; others are read on demand.
  final ParsedSources? sources;

  /// The limits of the project's configuration.
  final RuleLimits limits;

  bool? _hasProjectDir;
  Map<String, Map<String, Object?>>? _irByFile;
  List<Map<String, Object?>>? _screens;
  Map<String, Map<String, Object?>>? _screenById;
  List<Map<String, Object?>>? _edges;
  List<Map<String, Object?>>? _externalEntries;
  List<Map<String, Object?>>? _selfLoops;
  List<Map<String, Object?>>? _unresolvedNav;
  List<Map<String, Object?>>? _logic;
  List<Map<String, Object?>>? _triggers;
  List<Map<String, Object?>>? _apiCalls;
  List<Map<String, Object?>>? _storeOps;
  List<Map<String, Object?>>? _packages;
  List<Map<String, Object?>>? _codeFiles;
  Map<String, List<Map<String, Object?>>>? _classesByName;
  Map<String, Map<String, Object?>>? _varsByName;
  Map<String, Set<String>>? _supertypes;
  Set<String>? _usedClasses;
  Set<String>? _enabledPlatforms;
  Map<String, Object?>? _pubspecYaml;
  bool _pubspecParsed = false;
  List<String>? _pubspecLines;

  final Map<String, String?> _fileCache = {};
  final Map<String, ParseStringResult?> _astCache = {};

  /// Whether [projectRoot] points to an existing directory on disk.
  bool get hasProjectDir => _hasProjectDir ??=
      projectRoot.isNotEmpty && Directory(projectRoot).existsSync();

  /// IR records indexed by relative path (`f`).
  Map<String, Map<String, Object?>> get irByFile =>
      _irByFile ??= {for (final file in ir) ?asString(file['f']): file};

  /// All screens in [map].
  List<Map<String, Object?>> get screens =>
      _screens ??= asMapList(map['screens']);

  /// Screens indexed by their `id`.
  Map<String, Map<String, Object?>> get screenById => _screenById ??= {
    for (final screen in screens) ?asString(screen['id']): screen,
  };

  /// Navigation edges between screens.
  List<Map<String, Object?>> get edges => _edges ??= asMapList(map['edges']);

  /// Screens opened from outside any screen (deep links, notifications, etc.).
  List<Map<String, Object?>> get externalEntries =>
      _externalEntries ??= asMapList(map['ext']);

  /// Self-navigation loops where a screen reopens itself.
  List<Map<String, Object?>> get selfLoops =>
      _selfLoops ??= asMapList(map['selfl']);

  /// Navigation calls the map stage could not resolve.
  List<Map<String, Object?>> get unresolvedNav =>
      _unresolvedNav ??= asMapList(map['unres']);

  /// State holders discovered by the map stage.
  List<Map<String, Object?>> get logic => _logic ??= asMapList(map['logic']);

  /// UI action triggers traced by the map stage.
  List<Map<String, Object?>> get triggers =>
      _triggers ??= asMapList(map['trig']);

  /// API calls discovered by the map stage.
  List<Map<String, Object?>> get apiCalls =>
      _apiCalls ??= asMapList(map['api']);

  /// Local storage operations discovered by the map stage.
  List<Map<String, Object?>> get storeOps =>
      _storeOps ??= asMapList(map['store']);

  /// Declared packages from the map stage.
  List<Map<String, Object?>> get packages => _packages ??= asMapList(map['pk']);

  /// Code file entries from the code stage.
  List<Map<String, Object?>> get codeFiles =>
      _codeFiles ??= asMapList(code['files']);

  /// All class declarations across IR, grouped by simple class name.
  Map<String, List<Map<String, Object?>>> get classesByName {
    if (_classesByName != null) return _classesByName!;
    final result = <String, List<Map<String, Object?>>>{};
    for (final file in ir) {
      final filePath = asString(file['f']) ?? '';
      for (final cls in asMapList(file['classes'])) {
        final name = asString(cls['n']);
        if (name == null || name.isEmpty) continue;
        final withFile = cls.containsKey('f') ? cls : {...cls, 'f': filePath};
        (result[name] ??= []).add(withFile);
      }
    }
    return _classesByName = result;
  }

  /// All top-level and static constant variables across IR, indexed by name.
  Map<String, Map<String, Object?>> get varsByName {
    if (_varsByName != null) return _varsByName!;
    final result = <String, Map<String, Object?>>{};
    for (final file in ir) {
      final filePath = asString(file['f']) ?? '';
      for (final variable in asMapList(file['vars'])) {
        final name = asString(variable['n']);
        if (name == null || name.isEmpty) continue;
        final withFile = variable.containsKey('f')
            ? variable
            : {...variable, 'f': filePath};
        result.putIfAbsent(name, () => withFile);
      }
    }
    return _varsByName = result;
  }

  /// Direct supertypes (extends, implements, with) per class name.
  Map<String, Set<String>> get directSupertypes {
    if (_supertypes != null) return _supertypes!;
    final direct = <String, Set<String>>{};
    for (final entry in classesByName.entries) {
      final set = direct.putIfAbsent(entry.key, () => <String>{});
      for (final cls in entry.value) {
        final ext = baseTypeName(asString(cls['x']));
        if (ext != null && ext.isNotEmpty) set.add(ext);
        for (final iface in asStringList(cls['i'])) {
          final base = baseTypeName(iface);
          if (base != null && base.isNotEmpty) set.add(base);
        }
        for (final mixin in asStringList(cls['w'])) {
          final base = baseTypeName(mixin);
          if (base != null && base.isNotEmpty) set.add(base);
        }
      }
    }
    return _supertypes = direct;
  }

  /// Returns whether [subType] is equal to or a known subtype of [superType].
  bool isSubtypeOf(String subType, String superType) {
    final sub = stripNullability(subType);
    final sup = stripNullability(superType);
    if (sub == sup) return true;
    if (sup == 'Object' || sup == 'dynamic' || sub == 'dynamic') return true;
    if (sub == 'Never' || sub == 'Null') return true;

    final subBase = baseTypeName(sub) ?? sub;
    final supBase = baseTypeName(sup) ?? sup;

    // Built-in Dart type relationships.
    if (supBase == 'num' && (subBase == 'int' || subBase == 'double')) {
      return true;
    }
    if (supBase == 'Iterable' &&
        (subBase == 'List' || subBase == 'Set' || subBase == 'Queue')) {
      return true;
    }

    // Generic container check: e.g. List<Cat> vs List<Animal>.
    if (subBase == supBase) {
      final subArgs = splitGenericArgs(sub);
      final supArgs = splitGenericArgs(sup);
      if (subArgs.isEmpty || supArgs.isEmpty) return true;
      if (subArgs.length != supArgs.length) return false;
      for (var i = 0; i < subArgs.length; i++) {
        if (!isSubtypeOf(subArgs[i], supArgs[i])) return false;
      }
      return true;
    }

    // Traverse IR class hierarchy.
    final visited = <String>{subBase};
    final queue = <String>[subBase];
    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      final parents = directSupertypes[current];
      if (parents == null) continue;
      for (final parent in parents) {
        if (parent == supBase) return true;
        if (visited.add(parent)) queue.add(parent);
      }
    }
    return false;
  }

  /// Enabled platform names (e.g., `android`, `ios`, `web`, `macos`, `windows`, `linux`).
  Set<String> get enabledPlatforms {
    if (_enabledPlatforms != null) return _enabledPlatforms!;
    final result = <String>{};
    final has = asMap(map['has']);
    if (has != null) {
      for (final entry in has.entries) {
        if (entry.value == true) result.add(entry.key);
      }
    } else if (hasProjectDir) {
      for (final plat in const [
        'android',
        'ios',
        'web',
        'macos',
        'windows',
        'linux',
      ]) {
        if (Directory(p.join(projectRoot, plat)).existsSync()) {
          result.add(plat);
        }
      }
    }
    return _enabledPlatforms = result;
  }

  /// Reads a text file relative to [projectRoot], caching the result.
  /// Returns `null` if the file does not exist or cannot be read.
  String? readFile(String relativePath) {
    final normalized = normalizeRelPath(relativePath);
    if (_fileCache.containsKey(normalized)) return _fileCache[normalized];
    final known = sources?.content(normalized);
    if (known != null) return _fileCache[normalized] = known;
    if (!hasProjectDir || normalized.isEmpty) {
      return _fileCache[normalized] = null;
    }
    final rootCanonical = p.normalize(p.absolute(projectRoot));
    final full = p.normalize(p.join(rootCanonical, normalized));
    if (!p.isWithin(rootCanonical, full) && full != rootCanonical) {
      return _fileCache[normalized] = null;
    }
    final file = File(full);
    if (!file.existsSync()) return _fileCache[normalized] = null;
    try {
      return _fileCache[normalized] = file.readAsStringSync();
    } on FileSystemException {
      return _fileCache[normalized] = null;
    }
  }

  /// Parses a Dart file relative to [projectRoot] with `package:analyzer`,
  /// caching the AST result. Returns `null` if the file is unavailable.
  ParseStringResult? parseFile(String relativePath) {
    final normalized = normalizeRelPath(relativePath);
    if (_astCache.containsKey(normalized)) return _astCache[normalized];
    final known = sources?[normalized]?.result;
    if (known != null) return _astCache[normalized] = known;
    final content = readFile(normalized);
    if (content == null) return _astCache[normalized] = null;
    try {
      return _astCache[normalized] = parseString(
        content: content,
        throwIfDiagnostics: false,
        featureSet: FeatureSet.latestLanguageVersion(),
      );
    } catch (_) {
      return _astCache[normalized] = null;
    }
  }

  /// True when [name] is a class that no code outside itself (or its `State`)
  /// mentions. False when unsure, such as when a source file is unavailable.
  bool isUnusedClass(String? name) {
    if (name == null) return false;
    final used = _usedClasses ??= _collectUsedClasses();
    return used.isNotEmpty && !used.contains(name);
  }

  Set<String> _collectUsedClasses() {
    final used = <String>{};
    for (final file in ir) {
      final parsed = parseFile(asString(file['f']) ?? '');
      if (parsed == null) return const {};
      parsed.unit.accept(_ClassUseVisitor(used));
    }
    return used;
  }

  /// Parsed `pubspec.yaml` as a plain Dart map, or `null` if unavailable.
  Map<String, Object?>? get pubspecYaml {
    if (_pubspecParsed) return _pubspecYaml;
    _pubspecParsed = true;
    final content = readFile('pubspec.yaml');
    if (content == null) return null;
    try {
      final doc = loadYaml(content);
      final converted = yamlToDart(doc);
      if (converted is Map<String, Object?>) {
        _pubspecYaml = converted;
      }
    } catch (_) {
      _pubspecYaml = null;
    }
    return _pubspecYaml;
  }

  /// Lines of `pubspec.yaml` (0-indexed), or `null` if unavailable.
  List<String>? get pubspecLines {
    if (_pubspecLines != null) return _pubspecLines;
    final content = readFile('pubspec.yaml');
    if (content == null) return null;
    return _pubspecLines = content.split('\n');
  }

  /// Finds the 1-based line number of [key] in `pubspec.yaml`, optionally
  /// scoped under a top-level section such as `dependencies`. Returns 1 if not found.
  int findPubspecLine(String key, {String? underSection}) {
    final lines = pubspecLines;
    if (lines == null) return 1;
    var inSection = underSection == null;
    final keyPattern = RegExp('^\\s+${RegExp.escape(key)}\\s*:');
    final listItemPattern = RegExp(
      '^\\s*-\\s*[\'"]?${RegExp.escape(key)}[\'"]?\\s*(#.*)?\$',
    );
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (underSection != null) {
        if (RegExp('^${RegExp.escape(underSection)}\\s*:').hasMatch(line)) {
          inSection = true;
          continue;
        }
        if (inSection &&
            line.isNotEmpty &&
            !line.startsWith(' ') &&
            !line.startsWith('\t') &&
            !line.startsWith('#')) {
          inSection = false;
        }
      }
      if (!inSection) continue;
      if (keyPattern.hasMatch(line) || listItemPattern.hasMatch(line)) {
        return i + 1;
      }
    }
    return 1;
  }

  /// Resolves a string expression to a literal value using IR constants.
  /// Returns `null` if the expression is dynamic or cannot be resolved cleanly.
  String? resolveConstString(String? expr, {String? inClass}) {
    if (expr == null) return null;
    final trimmed = expr.trim();
    if (trimmed.isEmpty) return null;

    // Direct quoted string literal without interpolation.
    if ((trimmed.startsWith("'") && trimmed.endsWith("'")) ||
        (trimmed.startsWith('"') && trimmed.endsWith('"'))) {
      final inner = trimmed.substring(1, trimmed.length - 1);
      if (inner.contains(r'$') || inner.contains('{')) return null;
      return inner;
    }

    // Lookup in IR top-level / static string constants.
    final direct = varsByName[trimmed];
    if (direct != null) {
      final val = asString(direct['s']);
      if (val != null && !val.contains('{') && !val.contains(r'$')) return val;
    }
    if (inClass != null) {
      final scoped = varsByName['$inClass.$trimmed'];
      if (scoped != null) {
        final val = asString(scoped['s']);
        if (val != null && !val.contains('{') && !val.contains(r'$')) {
          return val;
        }
      }
    }
    return null;
  }

  /// Resolves the local pub cache directory path, or `null` if unavailable.
  String? resolvePubCacheDir() {
    if (pubCacheDir != null && pubCacheDir!.isNotEmpty) return pubCacheDir;
    final env = Platform.environment['PUB_CACHE'];
    if (env != null && env.isNotEmpty) return env;
    if (Platform.isWindows) {
      final localAppData = Platform.environment['LOCALAPPDATA'];
      if (localAppData != null && localAppData.isNotEmpty) {
        return p.join(localAppData, 'Pub', 'Cache');
      }
    }
    final home = Platform.environment['HOME'];
    if (home != null && home.isNotEmpty) {
      return p.join(home, '.pub-cache');
    }
    return null;
  }

  /// Returns true if the scanned project has any test files on disk or in [map].
  bool get hasTests {
    final ntest = asInt(map['ntest']);
    if (ntest != null && ntest > 0) return true;
    if (!hasProjectDir) return false;
    final testDir = Directory(p.join(projectRoot, 'test'));
    if (!testDir.existsSync()) return false;
    try {
      for (final entity in testDir.listSync(recursive: true)) {
        if (entity is File && entity.path.endsWith('_test.dart')) {
          return true;
        }
      }
    } on FileSystemException {
      return false;
    }
    return false;
  }

  /// Finds the 1-based line of an `import` directive in [fromFile] targeting
  /// [targetFile], or 1 if not found.
  int findImportLine(String fromFile, String targetFile) {
    final content = readFile(fromFile);
    if (content == null) return 1;
    final base = RegExp.escape(p.posix.basename(targetFile));
    final target = RegExp('[\'"/]$base[\'"]');
    final lines = content.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final trimmed = lines[i].trimLeft();
      if (trimmed.startsWith('import ') && target.hasMatch(trimmed)) {
        return i + 1;
      }
    }
    return 1;
  }
}

/// Collects names used by code other than the class of that name.
class _ClassUseVisitor extends RecursiveAstVisitor<void> {
  _ClassUseVisitor(this.used);

  final Set<String> used;

  @override
  void visitNamedType(NamedType node) {
    _record(node, node.name.lexeme);
    super.visitNamedType(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) => _record(node, node.name);

  void _record(AstNode node, String name) {
    final owner = node.thisOrAncestorOfType<ClassDeclaration>();
    if (owner != null) {
      if (owner.namePart.typeName.lexeme == name) return;
      final base = owner.extendsClause?.superclass.toSource() ?? '';
      if (base == 'State<$name>' || base == 'ConsumerState<$name>') return;
    }
    used.add(name);
  }
}

/// Safely converts a YAML node tree into plain Dart collections.
Object? yamlToDart(Object? node) {
  if (node is YamlMap) {
    return {
      for (final entry in node.entries)
        entry.key.toString(): yamlToDart(entry.value),
    };
  }
  if (node is YamlList) {
    return [for (final item in node) yamlToDart(item)];
  }
  return node;
}

/// Normalizes a relative project path to forward slashes without leading `./`.
String normalizeRelPath(String raw) {
  var result = raw.replaceAll('\\', '/').trim();
  while (result.startsWith('./')) {
    result = result.substring(2);
  }
  return result;
}

/// Safely casts an arbitrary JSON value to a string-keyed map.
Map<String, Object?>? asMap(Object? value) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {for (final e in value.entries) e.key.toString(): e.value};
  }
  return null;
}

/// Safely casts an arbitrary JSON value to a list.
List<Object?> asList(Object? value) =>
    value is List ? value.cast<Object?>() : const [];

/// Safely casts an arbitrary JSON list of maps.
List<Map<String, Object?>> asMapList(Object? value) {
  if (value is! List) return const [];
  final out = <Map<String, Object?>>[];
  for (final item in value) {
    final m = asMap(item);
    if (m != null) out.add(m);
  }
  return out;
}

/// Safely extracts a string from a JSON value.
String? asString(Object? value) => value is String ? value : null;

/// Safely extracts an integer from a JSON value.
int? asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return null;
}

/// Safely extracts a boolean from a JSON value (accepts `1`/`0` too).
bool asBool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  return false;
}

/// Safely extracts a list of strings from a JSON value.
List<String> asStringList(Object? value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is String) item,
  ];
}

/// Removes trailing `?` and outer whitespace from a Dart type string.
String stripNullability(String type) {
  var t = type.trim();
  while (t.endsWith('?')) {
    t = t.substring(0, t.length - 1).trim();
  }
  return t;
}

/// Returns the outer type name without generic arguments or nullability.
String? baseTypeName(String? type) {
  if (type == null) return null;
  final trimmed = stripNullability(type);
  if (trimmed.isEmpty) return null;
  final lt = trimmed.indexOf('<');
  final raw = lt >= 0 ? trimmed.substring(0, lt).trim() : trimmed;
  final dot = raw.lastIndexOf('.');
  return dot >= 0 ? raw.substring(dot + 1) : raw;
}

/// Splits top-level generic arguments from `Foo<A, Map<B, C>>` -> `['A', 'Map<B, C>']`.
List<String> splitGenericArgs(String type) {
  final start = type.indexOf('<');
  final end = type.lastIndexOf('>');
  if (start < 0 || end <= start) return const [];
  final inner = type.substring(start + 1, end);
  final result = <String>[];
  var depth = 0;
  var segStart = 0;
  for (var i = 0; i < inner.length; i++) {
    final ch = inner[i];
    if (ch == '<') {
      depth++;
    } else if (ch == '>') {
      depth--;
    } else if (ch == ',' && depth == 0) {
      result.add(inner.substring(segStart, i).trim());
      segStart = i + 1;
    }
  }
  final tail = inner.substring(segStart).trim();
  if (tail.isNotEmpty) result.add(tail);
  return result;
}

/// Deduplicates and sorts [Evidence] entries by file then line, ensuring line >= 1.
List<Evidence> dedupeEvidence(Iterable<Evidence> items) {
  final seen = <String>{};
  final result = <Evidence>[];
  for (final item in items) {
    final file = normalizeRelPath(item.file);
    final line = item.line < 1 ? 1 : item.line;
    final key = '$file:$line';
    if (seen.add(key)) {
      result.add(Evidence(file, line));
    }
  }
  result.sort((a, b) {
    final cmp = a.file.compareTo(b.file);
    return cmp != 0 ? cmp : a.line.compareTo(b.line);
  });
  return result;
}
