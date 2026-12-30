/// Builds the code architecture map (`code.json`) from IR, project map, and project root.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../scan/parsed_sources.dart';
import 'area_layer.dart';
import 'feature_grouping.dart';
import 'git_history.dart';
import 'import_resolver.dart';
import 'scc.dart';

final RegExp _stripCommentsAndStringsRx = RegExp(r"//.*|'(?:\\.|[^'\\\n])*'");
final RegExp _complexityTokenRx = RegExp(
  r'\b(?:if|for|while|case|catch)\b|&&|\|\||\?\?|\? ',
);
final RegExp _widgetBaseRx = RegExp(r'Widget$|^(?:Consumer)?State<');
final RegExp _widgetOrStateClassRx = RegExp(r'(?:Widget|State)$');
final RegExp _genericTailRx = RegExp(r'<.*');

const List<(String, String)> _systemCategories = [
  ('Firebase', r'firebase_'),
  (
    'Phone features',
    r'local_notifications|image_picker|share_plus|quick_actions|home_widget|app_settings|wakelock|sound_effect|device_info|displaymode|desktop_window|file_picker|cunning_scanner|image_gallery',
  ),
  ('Maps, web and video', r'google_maps|webview|youtube|url_launcher|unsplash'),
  ('Sign-in service', r'appauth|google_sign|apple_sign'),
];

const Set<(String, String)> _layerViolations = {
  ('domain', 'data'),
  ('domain', 'interface'),
  ('data', 'interface'),
  ('logic', 'interface'),
};

/// Builds the code map from [ir], [map], and [projectRoot].
///
/// The returned map matches the `<app>.code.json` schema. File ordering in
/// `files` (and indexes in `imp` and `cls[].q`) preserves the input [ir] order.
/// When [projectRoot] is not a git repository or `git` is unavailable, commit
/// and per-file churn counts (`commits` and `files[].ch`) are omitted.
///
/// [areaOverride] and [layerOverride] replace the inferred area or layer of a
/// file when they return a value. Pass [sources] of the same project to avoid
/// reading its files again.
Map<String, Object?> buildCodeMap({
  required List<Map<String, Object?>> ir,
  required Map<String, Object?> map,
  required String projectRoot,
  String? Function(String file)? areaOverride,
  String? Function(String file)? layerOverride,
  ParsedSources? sources,
}) {
  final packageName = _readPackageName(projectRoot);
  final gitHistory = readGitHistory(projectRoot);
  final testCoverage = _scanTests(projectRoot, packageName);

  final screenByFile = _indexScreens(map);
  final logicByFile = _indexLogic(map);
  final apiCounts = _countByFile(map['api']);
  final storeCounts = _countByFile(map['store']);

  final knownFiles = <String>{};
  for (final entry in ir) {
    final file = entry['f'];
    if (file is String) {
      knownFiles.add(file);
    }
  }

  final features = groupByFeature(knownFiles, screenByFile.keys.toSet());

  final fileOrder = <String>[];
  final fileIndex = <String, int>{};
  final filesByPath = <String, Map<String, Object?>>{};
  final importsByFile = <String, Set<String>>{};

  for (final entry in ir) {
    final file = entry['f'];
    if (file is! String || filesByPath.containsKey(file)) {
      continue;
    }

    final index = fileOrder.length;
    fileOrder.add(file);
    fileIndex[file] = index;

    final classes = _listOfMaps(entry['classes']);
    final kinds = _collectKinds(classes, logicByFile.containsKey(file));
    final resolvedImports = resolveFileImports(
      irEntry: entry,
      filePath: file,
      packageName: packageName,
      knownFiles: knownFiles,
    );
    importsByFile[file] = resolvedImports;

    final classNames = <String>[];
    for (final cls in classes) {
      final name = cls['n'];
      if (name is String) {
        classNames.add(name);
      }
      if (classNames.length >= 12) {
        break;
      }
    }

    final stem = p.posix.basenameWithoutExtension(file);
    final isTested =
        testCoverage.importedFiles.contains(file) ||
        testCoverage.testStems.contains(stem);

    final record = <String, Object?>{
      'f': file,
      'a': areaOverride?.call(file) ?? features[file] ?? inferArea(file),
      'y': layerOverride?.call(file) ?? inferLayer(file, kinds),
      'n': entry['lines'] ?? 0,
      'x': _computeComplexity(
        sources?.content(file) ?? _readIfPresent(p.join(projectRoot, file)),
      ),
      if (gitHistory != null) 'ch': gitHistory.fileChanges[file] ?? 0,
      'cl': classNames,
      's': screenByFile[file],
      'g': logicByFile[file],
      'p': apiCounts[file] ?? 0,
      'st': storeCounts[file] ?? 0,
      't': isTested ? 1 : 0,
    };
    filesByPath[file] = record;
  }

  final inboundCounts = <String, int>{};
  for (final targets in importsByFile.values) {
    for (final target in targets) {
      inboundCounts[target] = (inboundCounts[target] ?? 0) + 1;
    }
  }
  for (final file in fileOrder) {
    final record = filesByPath[file]!;
    record['in'] = inboundCounts[file] ?? 0;
    record['out'] = importsByFile[file]?.length ?? 0;
  }

  final areaEdges = <(String, String), int>{};
  final layerEdges = <(String, String), int>{};
  final areaGraph = <String, Set<String>>{};
  final violations = <Map<String, Object?>>[];

  for (final from in fileOrder) {
    final fromRecord = filesByPath[from]!;
    final fromArea = fromRecord['a'] as String;
    final fromLayer = fromRecord['y'] as String;
    final targets = importsByFile[from] ?? const <String>{};

    for (final to in targets) {
      final toRecord = filesByPath[to]!;
      final toArea = toRecord['a'] as String;
      final toLayer = toRecord['y'] as String;

      if (fromArea != toArea) {
        areaEdges[(fromArea, toArea)] =
            (areaEdges[(fromArea, toArea)] ?? 0) + 1;
        areaGraph.putIfAbsent(fromArea, () => <String>{}).add(toArea);
      }
      if (fromLayer != toLayer) {
        layerEdges[(fromLayer, toLayer)] =
            (layerEdges[(fromLayer, toLayer)] ?? 0) + 1;
      }
      if (_layerViolations.contains((fromLayer, toLayer))) {
        violations.add({'a': from, 'b': to, 'w': '$fromLayer \u2192 $toLayer'});
      }
    }
  }

  final fileCycles = findStronglyConnectedComponents(importsByFile);
  final areaCycles = findStronglyConnectedComponents(areaGraph);

  final systemCounts = _countSystemIntegrations(
    ir: ir,
    filesByPath: filesByPath,
    apiCounts: apiCounts,
    storeCounts: storeCounts,
  );

  final classesSummary = _buildClassSummaries(ir, fileIndex);

  final impList = <List<int>>[];
  for (final from in fileOrder) {
    final fromIdx = fileIndex[from]!;
    final sortedTargets = (importsByFile[from] ?? const <String>{}).toList()
      ..sort();
    for (final to in sortedTargets) {
      impList.add([fromIdx, fileIndex[to]!]);
    }
  }

  final slimFiles = <Map<String, Object?>>[
    for (final file in fileOrder) _slimMap(filesByPath[file]!),
  ];

  final result = <String, Object?>{
    'cls': classesSummary.map(_slimMap).toList(),
    'sys': _sortedPairCounts(systemCounts),
    'files': slimFiles,
    'imp': impList,
    'ae': _sortedPairCounts(areaEdges),
    'le': _sortedPairCounts(layerEdges),
    'fc': fileCycles.map((cycle) => cycle.length).toList(),
    'fcx': fileCycles
        .take(4)
        .map((cycle) => (cycle.toList()..sort()).take(12).toList())
        .toList(),
    'ac': areaCycles.take(3).toList(),
    'viol': violations.take(60).toList(),
    'nviol': violations.length,
    if (gitHistory != null) 'commits': gitHistory.commitCount,
  };

  return result;
}

String? _readPackageName(String projectRoot) {
  final pubspecFile = File(p.join(projectRoot, 'pubspec.yaml'));
  if (!pubspecFile.existsSync()) {
    return null;
  }
  try {
    final doc = loadYaml(pubspecFile.readAsStringSync());
    if (doc is YamlMap) {
      final name = doc['name'];
      if (name is String && name.isNotEmpty) {
        return name;
      }
    }
  } catch (_) {
    return null;
  }
  return null;
}

class _TestCoverage {
  const _TestCoverage(this.testStems, this.importedFiles);

  final Set<String> testStems;
  final Set<String> importedFiles;
}

_TestCoverage _scanTests(String projectRoot, String? packageName) {
  final testDir = Directory(p.join(projectRoot, 'test'));
  if (!testDir.existsSync()) {
    return const _TestCoverage({}, {});
  }

  final stems = <String>{};
  final imported = <String>{};
  final importRx = (packageName != null && packageName.isNotEmpty)
      ? RegExp(
          "import\\s+['\"]package:${RegExp.escape(packageName)}/([^'\"]+)['\"]",
        )
      : null;

  for (final entity in testDir.listSync(recursive: true, followLinks: false)) {
    if (entity is! File) {
      continue;
    }
    final path = entity.path;
    if (!path.endsWith('.dart')) {
      continue;
    }
    if (path.endsWith('_test.dart')) {
      final base = p.basename(path);
      stems.add(base.substring(0, base.length - '_test.dart'.length));
    }
    if (importRx != null) {
      final content = _readFileLossy(entity);
      for (final match in importRx.allMatches(content)) {
        final rel = match.group(1);
        if (rel != null && rel.isNotEmpty) {
          imported.add('lib/$rel');
        }
      }
    }
  }

  return _TestCoverage(stems, imported);
}

Map<String, String> _indexScreens(Map<String, Object?> map) {
  final result = <String, String>{};
  for (final screen in _listOfMaps(map['screens'])) {
    final file = screen['f'];
    final id = screen['id'];
    if (file is String && id is String) {
      result[file] = id;
    }
  }
  return result;
}

Map<String, List<String>> _indexLogic(Map<String, Object?> map) {
  final result = <String, List<String>>{};
  for (final entry in _listOfMaps(map['logic'])) {
    final file = entry['f'];
    final name = entry['n'];
    if (file is String && name is String) {
      result.putIfAbsent(file, () => <String>[]).add(name);
    }
  }
  return result;
}

Map<String, int> _countByFile(Object? rawList) {
  final counts = <String, int>{};
  for (final entry in _listOfMaps(rawList)) {
    final file = entry['f'];
    if (file is String) {
      counts[file] = (counts[file] ?? 0) + 1;
    }
  }
  return counts;
}

Set<String> _collectKinds(List<Map<String, Object?>> classes, bool hasLogic) {
  final kinds = <String>{};
  for (final cls in classes) {
    final ext = cls['x'];
    if (ext is String && _widgetBaseRx.hasMatch(ext)) {
      kinds.add('widget');
      break;
    }
  }
  if (hasLogic) {
    kinds.add('state');
  }
  return kinds;
}

String _readIfPresent(String path) {
  final file = File(path);
  return file.existsSync() ? _readFileLossy(file) : '';
}

int _computeComplexity(String source) {
  final stripped = source.replaceAll(_stripCommentsAndStringsRx, '');
  return _complexityTokenRx.allMatches(stripped).length;
}

String _readFileLossy(File file) {
  try {
    return file.readAsStringSync();
  } on FileSystemException {
    try {
      return utf8.decode(file.readAsBytesSync(), allowMalformed: true);
    } on FileSystemException {
      return '';
    }
  } on FormatException {
    return utf8.decode(file.readAsBytesSync(), allowMalformed: true);
  }
}

Map<(String, String), int> _countSystemIntegrations({
  required List<Map<String, Object?>> ir,
  required Map<String, Map<String, Object?>> filesByPath,
  required Map<String, int> apiCounts,
  required Map<String, int> storeCounts,
}) {
  final counts = <(String, String), int>{};
  final compiledCategories = [
    for (final (name, pattern) in _systemCategories) (name, RegExp(pattern)),
  ];

  for (final entry in ir) {
    final file = entry['f'];
    if (file is! String) {
      continue;
    }
    final record = filesByPath[file];
    if (record == null) {
      continue;
    }
    final area = record['a'] as String;

    final packages = <String>{};
    for (final key in const ['imports', 'exports']) {
      final raw = entry[key];
      if (raw is! List) {
        continue;
      }
      for (final uri in raw) {
        if (uri is String && uri.startsWith('package:')) {
          final pkg = extractPackageName(uri);
          if (pkg != null) {
            packages.add(pkg);
          }
        }
      }
    }

    for (final (name, rx) in compiledCategories) {
      if (packages.any(rx.hasMatch)) {
        counts[(area, name)] = (counts[(area, name)] ?? 0) + 1;
      }
    }

    final apiCount = apiCounts[file] ?? 0;
    if (apiCount > 0) {
      counts[(area, 'Server')] = (counts[(area, 'Server')] ?? 0) + apiCount;
    }

    final storeCount = storeCounts[file] ?? 0;
    if (storeCount > 0) {
      counts[(area, 'Device storage')] =
          (counts[(area, 'Device storage')] ?? 0) + storeCount;
    }
  }

  return counts;
}

List<Map<String, Object?>> _buildClassSummaries(
  List<Map<String, Object?>> ir,
  Map<String, int> fileIndex,
) {
  final summaries = <Map<String, Object?>>[];
  for (final entry in ir) {
    final file = entry['f'];
    if (file is! String) {
      continue;
    }
    final q = fileIndex[file];
    if (q == null) {
      continue;
    }

    for (final cls in _listOfMaps(entry['classes'])) {
      final name = cls['n'];
      if (name is! String || name.startsWith('_')) {
        continue;
      }
      final rawExt = cls['x'] as String?;
      final baseExt = (rawExt ?? '').replaceAll(_genericTailRx, '');
      if (_widgetOrStateClassRx.hasMatch(baseExt) &&
          !baseExt.contains('Equatable')) {
        continue;
      }

      final fields = <List<String>>[];
      final rawFields = cls['fields'];
      if (rawFields is Map) {
        for (final fieldEntry in rawFields.entries) {
          final key = fieldEntry.key;
          final val = fieldEntry.value;
          if (key is String && !key.startsWith('_') && val is String) {
            fields.add([key, _truncate(val, 44)]);
            if (fields.length >= 9) {
              break;
            }
          }
        }
      }

      final interfaces = <String>[];
      final rawInterfaces = cls['i'];
      if (rawInterfaces is List) {
        for (final item in rawInterfaces) {
          if (item is String) {
            interfaces.add(_truncate(item, 40));
            if (interfaces.length >= 3) {
              break;
            }
          }
        }
      }

      final methods = <String>[];
      for (final m in _listOfMaps(cls['m'])) {
        final mName = m['n'];
        if (mName is String &&
            !mName.startsWith('_') &&
            !mName.startsWith('new') &&
            !mName.startsWith('build')) {
          methods.add(mName);
          if (methods.length >= 8) {
            break;
          }
        }
      }

      summaries.add({
        'n': name,
        'x': (rawExt != null && rawExt.isNotEmpty)
            ? _truncate(rawExt, 50)
            : null,
        'i': interfaces,
        'q': q,
        'l': cls['l'],
        'fl': fields,
        'm': methods,
      });
    }
  }
  return summaries;
}

List<List<Object>> _sortedPairCounts(Map<(String, String), int> counts) {
  final entries = counts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  return [
    for (final entry in entries) [entry.key.$1, entry.key.$2, entry.value],
  ];
}

Map<String, Object?> _slimMap(Map<String, Object?> input) {
  final out = <String, Object?>{};
  for (final entry in input.entries) {
    final value = entry.value;
    if (value == null || value == '') {
      continue;
    }
    if (value is List && value.isEmpty) {
      continue;
    }
    out[entry.key] = value;
  }
  return out;
}

List<Map<String, Object?>> _listOfMaps(Object? raw) {
  if (raw is! List) {
    return const [];
  }
  final out = <Map<String, Object?>>[];
  for (final item in raw) {
    if (item is Map<String, Object?>) {
      out.add(item);
    } else if (item is Map) {
      out.add(Map<String, Object?>.from(item));
    }
  }
  return out;
}

String _truncate(String value, int maxLength) {
  if (value.length <= maxLength) {
    return value;
  }
  return value.substring(0, maxLength);
}
