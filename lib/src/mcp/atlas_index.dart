import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;

import '../atlas.dart';
import '../diff/baseline.dart';
import '../project/overrides.dart';
import '../project/project_layer.dart';
import '../scan/atlas_exception.dart';
import '../scan/saved_map.dart';
import 'atlas_expanders.dart';
import 'notes_store.dart';
import 'safety.dart';
import 'staleness.dart';

/// Hard upper bound on serialized JSON characters per MCP tool response.
const int maxResponseChars = 20000;

/// Target upper bound leaving headroom for envelope fields when packing lists.
const int _targetPackedChars = 19400;

/// Languages listed with their number of texts; the total is always given.
const int _maxIncompleteLanguages = 5;

/// Screens and state holders listed as affected by a file, the nearest first.
/// Import cycles connect most of a large app, so the far ones say little.
const int _maxAffected = 15;

/// Files listed as not read in full; the total is always given.
const int _maxUnreadFiles = 20;

/// Exception thrown for invalid tool arguments or missing items.
class ToolInputException implements Exception {
  const ToolInputException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Indexed, expanded view over an [Atlas] snapshot for MCP queries.
class AtlasIndex {
  AtlasIndex({required this.atlas, required this.projectRoot}) {
    final layer = ProjectLayer.load(projectRoot);
    view = applyProjectLayer(atlas, layer, projectRoot: projectRoot);
    evidenceFiles = <String>{
      for (final entry in <OverrideEntry>[
        ...layer.overrides.screens,
        ...layer.overrides.edges,
        ...layer.overrides.api,
      ])
        ?_safeEvidenceFile(entry.evidence.file),
    };
    _build();
  }

  String? _safeEvidenceFile(String file) {
    try {
      return resolveSafeProjectPath(
        projectRoot: projectRoot,
        inputPath: file,
      ).relativePath;
    } on UnsafePathException {
      return null;
    }
  }

  /// The scanned map, without the project layer.
  final Atlas atlas;
  final String projectRoot;

  /// [atlas] with the project layer applied; every query reads this.
  late final ProjectView view;

  /// The source files the overrides cite; a change there can make one stale.
  late final Set<String> evidenceFiles;

  final Map<String, String> _fileArea = <String, String>{};
  final Map<String, int> _fileIndexByPath = <String, int>{};
  final List<Map<String, Object?>> _files = <Map<String, Object?>>[];
  final List<List<int>> _reverseImports = <List<int>>[];
  final List<List<int>> _forwardImports = <List<int>>[];
  final List<Map<String, Object?>> _classes = <Map<String, Object?>>[];

  final List<Map<String, Object?>> _screens = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _edges = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _tabEdges = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _externalOpens = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _selfLoops = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _unresolved = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _stateHolders = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _triggers = <Map<String, Object?>>[];
  final Map<String, List<Map<String, Object?>>> _reactiveListeners =
      <String, List<Map<String, Object?>>>{};
  final List<Map<String, Object?>> _apiCalls = <Map<String, Object?>>[];

  /// What starts each request, by its id.
  final Map<Object?, List<Map<String, Object?>>> _apiUses = {};
  final List<Map<String, Object?>> _storageCalls = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _models = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _overlays = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _hardcodedTexts = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _packages = <Map<String, Object?>>[];
  final List<Map<String, Object?>> _findings = <Map<String, Object?>>[];

  final Set<String> _knownFiles = <String>{};

  void _build() {
    final rawFiles = readMapList(atlas.code, 'files');
    for (var i = 0; i < rawFiles.length; i++) {
      final expanded = expandFileEntry(rawFiles[i]);
      final file = expanded['file'] as String;
      _files.add(expanded);
      _fileIndexByPath[file] = i;
      _knownFiles.add(file);
      final area = expanded['area'] as String?;
      if (area != null) {
        _fileArea[file] = area;
      }
      _reverseImports.add(<int>[]);
      _forwardImports.add(<int>[]);
    }

    final rawImp = atlas.code['imp'];
    if (rawImp is List) {
      for (final pair in rawImp) {
        if (pair is List && pair.length >= 2) {
          final fromIdx = pair[0] is int ? pair[0] as int : null;
          final toIdx = pair[1] is int ? pair[1] as int : null;
          if (fromIdx != null &&
              toIdx != null &&
              fromIdx >= 0 &&
              fromIdx < _files.length &&
              toIdx >= 0 &&
              toIdx < _files.length) {
            _forwardImports[fromIdx].add(toIdx);
            _reverseImports[toIdx].add(fromIdx);
          }
        }
      }
    }

    for (final rawCls in readMapList(atlas.code, 'cls')) {
      final q = readInt(rawCls, 'q');
      final file = (q != null && q >= 0 && q < _files.length)
          ? _files[q]['file'] as String
          : '';
      if (file.isNotEmpty) {
        _knownFiles.add(file);
      }
      _classes.add(expandClassEntry(rawCls, file: file));
    }

    for (final rawScreen in readMapList(view.map, 'screens')) {
      final file = readString(rawScreen, 'f') ?? '';
      _recordKnownFile(file);
      final expanded = expandScreen(
        rawScreen,
        area: readString(rawScreen, 'area') ?? _fileArea[file],
      );
      _screens.add(expanded);

      final route = expanded['route'] as String?;
      final screenId = expanded['id'] as String;
      if (route != null && route.startsWith('tab in ')) {
        final parentId = route.substring('tab in '.length).trim();
        if (parentId.isNotEmpty) {
          _tabEdges.add(<String, Object?>{
            'fromScreen': parentId,
            'toScreen': screenId,
            'navigationMethod': 'tab',
            'file': file,
            if (expanded['line'] != null) 'line': expanded['line'],
          });
        }
      }
    }

    for (final rawEdge in readMapList(view.map, 'edges')) {
      final edge = expandEdge(rawEdge);
      // A link added by an override must not make its file readable.
      if (rawEdge['src'] == null) {
        _recordKnownFile(edge['file'] as String? ?? '');
      }
      _edges.add(edge);
    }

    for (final rawExt in readMapList(view.map, 'ext')) {
      final file = readString(rawExt, 'f') ?? '';
      _recordKnownFile(file);
      _externalOpens.add(<String, Object?>{
        'toScreen': readString(rawExt, 'b') ?? '',
        'file': file,
        if (readInt(rawExt, 'l') != null) 'line': readInt(rawExt, 'l'),
        ...expandCallers(rawExt),
      });
    }

    for (final rawSelf in readMapList(view.map, 'selfl')) {
      final file = readString(rawSelf, 'f') ?? '';
      _recordKnownFile(file);
      _selfLoops.add(<String, Object?>{
        'fromScreen': readString(rawSelf, 'a') ?? '',
        'toScreen': readString(rawSelf, 'b') ?? '',
        'file': file,
        if (readInt(rawSelf, 'l') != null) 'line': readInt(rawSelf, 'l'),
        ...expandCallers(rawSelf),
      });
    }

    for (final rawUnres in readMapList(view.map, 'unres')) {
      final expanded = expandUnresolved(rawUnres);
      _recordKnownFile(expanded['file'] as String? ?? '');
      _unresolved.add(expanded);
    }

    for (final rawLogic in readMapList(view.map, 'logic')) {
      final file = readString(rawLogic, 'f') ?? '';
      _recordKnownFile(file);
      _stateHolders.add(expandStateHolder(rawLogic, area: _fileArea[file]));
    }

    for (final rawTrig in readMapList(view.map, 'trig')) {
      final trig = expandTrigger(rawTrig);
      _recordKnownFile(trig['file'] as String? ?? '');
      _triggers.add(trig);
    }

    final rawRx = view.map['rx'];
    if (rawRx is Map) {
      for (final entry in rawRx.entries) {
        final stateName = sanitizeText(entry.key.toString());
        final listeners = <Map<String, Object?>>[];
        if (entry.value is List) {
          for (final item in entry.value as List) {
            if (item is Map) {
              final m = item.cast<String, Object?>();
              final file = readString(m, 'f') ?? '';
              _recordKnownFile(file);
              listeners.add(<String, Object?>{
                'state': stateName,
                if (readString(m, 'w') != null) 'widget': readString(m, 'w'),
                if (readString(m, 'x') != null) 'action': readString(m, 'x'),
                'file': file,
                if (readInt(m, 'l') != null) 'line': readInt(m, 'l'),
              });
            }
          }
        }
        _reactiveListeners[stateName] = listeners;
      }
    }

    final rawApis = readMapList(view.map, 'api');
    final apiKeyCounts = <String, int>{};
    for (final rawApi in rawApis) {
      final baseId =
          '${readString(rawApi, 'v') ?? ''} ${readString(rawApi, 'u') ?? ''}'
              .trim();
      apiKeyCounts[baseId] = (apiKeyCounts[baseId] ?? 0) + 1;
    }
    for (final rawApi in rawApis) {
      final file = readString(rawApi, 'f') ?? '';
      final line = readInt(rawApi, 'l');
      _recordKnownFile(file);
      final baseId =
          '${readString(rawApi, 'v') ?? ''} ${readString(rawApi, 'u') ?? ''}'
              .trim();
      final id = (apiKeyCounts[baseId] ?? 0) > 1
          ? '$baseId ($file:${line ?? 0})'
          : baseId;
      _apiCalls.add(expandApiCall(rawApi, id: id, area: _fileArea[file]));
      _apiUses[id] = expandApiUses(rawApi);
    }

    for (final rawStore in readMapList(view.map, 'store')) {
      final file = readString(rawStore, 'f') ?? '';
      final line = readInt(rawStore, 'l');
      _recordKnownFile(file);
      final op = readString(rawStore, 'op') ?? '';
      final backend = readString(rawStore, 'on') ?? '';
      final key = readString(rawStore, 'k') ?? '';
      final id = '$op $backend:$key ($file:${line ?? 0})'.trim();
      _storageCalls.add(
        expandStorageCall(rawStore, id: id, area: _fileArea[file]),
      );
    }

    for (final rawModel in readMapList(view.map, 'models')) {
      final file = readString(rawModel, 'f') ?? '';
      _recordKnownFile(file);
      _models.add(expandModel(rawModel, area: _fileArea[file]));
    }

    for (final rawOvl in readMapList(view.map, 'ovl')) {
      final file = readString(rawOvl, 'f') ?? '';
      final line = readInt(rawOvl, 'l');
      _recordKnownFile(file);
      final kind = readString(rawOvl, 'k') ?? '';
      final name = readString(rawOvl, 'n') ?? '';
      final id = '$kind:$name ($file:${line ?? 0})'.trim();
      _overlays.add(expandOverlay(rawOvl, id: id, area: _fileArea[file]));
    }

    for (final rawHard in readMapList(view.map, 'hard')) {
      final file = readString(rawHard, 'f') ?? '';
      _recordKnownFile(file);
      _hardcodedTexts.add(<String, Object?>{
        if (readString(rawHard, 's') != null) 'text': readString(rawHard, 's'),
        if (readString(rawHard, 'c') != null)
          'className': readString(rawHard, 'c'),
        'file': file,
        if (readInt(rawHard, 'l') != null) 'line': readInt(rawHard, 'l'),
      });
    }

    final pubspecLines = _readPubspecLines();
    for (final rawPk in readMapList(view.map, 'pk')) {
      final name = readString(rawPk, 'n') ?? '';
      final file = readString(rawPk, 'f') ?? 'pubspec.yaml';
      final line = readInt(rawPk, 'l') ?? pubspecLines[name];
      _packages.add(expandPackage(rawPk, file: file, line: line));
    }

    _buildFindings();
  }

  void _recordKnownFile(String file) {
    if (file.isNotEmpty && !file.endsWith('/')) {
      _knownFiles.add(file);
    }
  }

  Map<String, int> _readPubspecLines() {
    final pubspecFile = File(p.join(projectRoot, 'pubspec.yaml'));
    if (!pubspecFile.existsSync()) {
      return const <String, int>{};
    }
    final result = <String, int>{};
    try {
      final lines = pubspecFile.readAsLinesSync();
      final depRegex = RegExp(r'^\s{2}([a-zA-Z0-9_]+)\s*:');
      for (var i = 0; i < lines.length; i++) {
        final match = depRegex.firstMatch(lines[i]);
        if (match != null) {
          result[match.group(1)!] = i + 1;
        }
      }
    } on FileSystemException {
      return const <String, int>{};
    }
    return result;
  }

  void _buildFindings() {
    if (atlas.findings.isNotEmpty) {
      for (final finding in view.findings) {
        final first = finding.evidence.first;
        _recordKnownFile(first.file);
        _findings.add(
          <String, Object?>{
            'id': '${finding.rule} (${first.file}:${first.line})',
            'rule': sanitizeText(finding.rule),
            'severity': finding.severity.name,
            'title': sanitizeText(finding.title),
            'detail': sanitizeText(finding.detail),
            if (finding.fix != null) 'fix': sanitizeText(finding.fix!),
            'area': _fileArea[first.file],
            'file': sanitizeText(first.file),
            'line': first.line,
            'evidence': <Map<String, Object?>>[
              for (final ev in finding.evidence)
                <String, Object?>{
                  'file': sanitizeText(ev.file),
                  'line': ev.line,
                },
            ],
          }..removeWhere((_, v) => v == null),
        );
      }
      return;
    }

    for (final rawFind in readMapList(view.map, 'find')) {
      final file = readString(rawFind, 'f') ?? '';
      final line = readInt(rawFind, 'l') ?? 0;
      _recordKnownFile(file);
      final rule = readString(rawFind, 'rule') ?? 'finding';
      _findings.add(<String, Object?>{
        'id': '$rule ($file:$line)',
        'rule': rule,
        'severity': readString(rawFind, 'sev') ?? 'note',
        'title': readString(rawFind, 't') ?? '',
        'detail': readString(rawFind, 'd') ?? '',
        if (_fileArea[file] != null) 'area': _fileArea[file],
        'file': file,
        'line': line,
        'evidence': <Map<String, Object?>>[
          <String, Object?>{'file': file, 'line': line},
        ],
      });
    }
  }

  /// Returns whether [file] is present in the scanned atlas.
  bool containsFile(String relativePath) => _knownFiles.contains(relativePath);

  /// Returns a compact summary of the entire project map.
  Map<String, Object?> overview() {
    final severityCounts = <String, int>{'bug': 0, 'risk': 0, 'note': 0};
    for (final finding in _findings) {
      final sev = finding['severity'] as String? ?? 'note';
      severityCounts[sev] = (severityCounts[sev] ?? 0) + 1;
    }

    final areas = <String, int>{};
    final layers = <String, int>{};
    for (final f in _files) {
      final area = f['area'] as String?;
      final layer = f['layer'] as String?;
      if (area != null) areas[area] = (areas[area] ?? 0) + 1;
      if (layer != null) layers[layer] = (layers[layer] ?? 0) + 1;
    }

    final rawFc = atlas.code['fc'];
    final importCyclesCount = rawFc is List ? rawFc.length : 0;
    final rawAc = atlas.code['ac'];
    final areaCyclesCount = rawAc is List ? rawAc.length : 0;
    final violCount =
        readInt(atlas.code, 'nviol') ?? readMapList(atlas.code, 'viol').length;

    final response = <String, Object?>{
      'project': <String, Object?>{
        'name': sanitizeText(atlas.meta.name),
        'package': sanitizeText(atlas.meta.package),
        'generatedAt': atlas.meta.generatedAt.toUtc().toIso8601String(),
        'toolVersion': sanitizeText(atlas.meta.toolVersion),
        if (atlas.meta.commit != null)
          'commit': sanitizeText(atlas.meta.commit!),
        'dirty': atlas.meta.dirty,
        if (atlas.meta.repositoryUrl != null)
          'repositoryUrl': sanitizeText(atlas.meta.repositoryUrl!),
      },
      'counts': <String, Object?>{
        'screens': _screens.length,
        'navigationEdges': _edges.length,
        'stateHolders': _stateHolders.length,
        'triggers': _triggers.length,
        'apiCalls': _apiCalls.length,
        'storageCalls': _storageCalls.length,
        'models': _models.length,
        'overlays': _overlays.length,
        'packages': _packages.length,
        'files': _files.length,
        'findings': _findings.length,
        'findingsBySeverity': severityCounts,
        'unresolvedNavigation': _unresolved.length,
        'importCycles': importCyclesCount,
        'areaCycles': areaCyclesCount,
        'layerViolations': violCount,
      },
      'areas': areas,
      'layers': layers,
      if (view.map['has'] != null)
        'platforms': sanitizeJsonValue(view.map['has']),
      'i18n': ?_translationSummary(),
      'coverage': _expandCoverage(),
      if (!view.isEmpty)
        'projectLayer': <String, Object?>{
          ...view.status.toJson(),
          'problems': view.problems.length,
        },
      'truncated': false,
      'stale': _isStale(const <String>[]),
    };

    return _enforceBudgetOnMap(response);
  }

  /// The languages, and only those with the most missing texts in detail.
  Map<String, Object?>? _translationSummary() {
    final raw = view.map['i18n'];
    if (raw is! Map) return null;
    final i18n = raw.cast<String, Object?>();
    final total = readInt(i18n, 'total') ?? 0;
    final languages = readMapList(i18n, 'langs');
    int count(Map<String, Object?> language) => readInt(language, 'n') ?? 0;
    final incomplete = [
      for (final language in languages)
        if (count(language) < total) language,
    ]..sort((a, b) => count(a).compareTo(count(b)));
    return <String, Object?>{
      'texts': total,
      'languages': [for (final l in languages) ?readString(l, 'c')],
      'incompleteCount': incomplete.length,
      if (incomplete.isNotEmpty)
        'mostIncomplete': <Map<String, Object?>>[
          for (final language in incomplete.take(_maxIncompleteLanguages))
            <String, Object?>{
              'language': readString(language, 'c') ?? '',
              'translated': count(language),
            },
        ],
    };
  }

  /// Whether [files] (all scanned files when empty) changed since the scan, or
  /// the project has files the scan never saw. An answer about one file only
  /// needs [isMapStaleForFiles].
  bool _isStale(Iterable<String> files) =>
      isMapStaleForFiles(atlas, projectRoot, files) ||
      hasUnscannedFiles(atlas, projectRoot);

  /// Files the scan could not read in full, as many as fit in one answer.
  List<Map<String, Object?>> _unreadFiles() => [
    for (final file in atlas.meta.unreadFiles.take(_maxUnreadFiles))
      <String, Object?>{
        'file': sanitizeText(file.file, maxLength: 240),
        'line': file.line,
        'reason': sanitizeText(redactSecrets(file.reason), maxLength: 200),
      },
  ];

  /// Resolved and total of each category.
  Map<String, Object?> coverage() => _expandCoverage();

  /// What the scan found but could not resolve, in file order. Each entry has
  /// `gap` (`file`, `navigation`, `api` or `trigger`), `file`, `line` and `text`.
  /// [isUnresolvedUrl] says whether a request address is unreadable.
  List<Map<String, Object?>> gaps({
    required bool Function(String url) isUnresolvedUrl,
  }) {
    Map<String, Object?> gap(
      String kind,
      Map<String, Object?> item,
      Object? text,
    ) => <String, Object?>{
      'gap': kind,
      'file': item['file'],
      if (item['line'] != null) 'line': item['line'],
      'widget': ?item['widget'],
      'text': ?text,
    };
    final result = <Map<String, Object?>>[
      for (final file in atlas.meta.unreadFiles)
        gap('file', {
          'file': file.file,
          'line': file.line,
        }, redactSecrets(file.reason)),
      for (final item in _unresolved)
        gap('navigation', item, item['sourceText']),
      for (final item in _apiCalls)
        if (isUnresolvedUrl(item['url'] as String? ?? ''))
          gap('api', item, item['url']),
      for (final item in _triggers)
        if (item['trace'] == null) gap('trigger', item, item['callback']),
    ];
    return result..sort((a, b) {
      final file = '${a['file']}'.compareTo('${b['file']}');
      if (file != 0) return file;
      return (a['line'] as int? ?? 0).compareTo(b['line'] as int? ?? 0);
    });
  }

  /// Lists items of a specific [kind], optionally filtered by [area] and [text].
  Map<String, Object?> listItems({
    required String kind,
    String? area,
    String? text,
    bool newSinceBaseline = false,
    int limit = 50,
    String? cursor,
  }) {
    if (newSinceBaseline && kind != 'findings') {
      throw const ToolInputException(
        '"newSinceBaseline" only applies to kind "findings".',
      );
    }
    final items = newSinceBaseline
        ? _findingsSinceBaseline()
        : _itemsForKind(kind);
    final areaLower = area?.trim().toLowerCase();
    final textLower = text?.trim().toLowerCase();

    final filtered = <Map<String, Object?>>[
      for (final item in items)
        if (_matchesArea(item, areaLower) && _matchesText(item, textLower))
          item,
    ];

    final offset = _parseCursor(cursor, filtered.length);
    final clampedLimit = limit.clamp(1, 200);

    return _paginate(
      items: filtered,
      offset: offset,
      limit: clampedLimit,
      envelopeBuilder: (page, truncated, nextCursor) => <String, Object?>{
        'kind': kind,
        'totalMatched': filtered.length,
        if (kind == 'findings' && !view.isEmpty)
          'suppressed': view.status.suppressed,
        if (newSinceBaseline) 'baseline': defaultBaselineName,
        'count': page.length,
        'items': page,
        'truncated': truncated,
        'nextCursor': ?nextCursor,
        'stale': _isStale(_filesFromItems(page)),
      },
    );
  }

  /// The findings the default baseline file of the project does not cover.
  List<Map<String, Object?>> _findingsSinceBaseline() {
    final path = p.join(projectRoot, defaultBaselineName);
    final type = FileSystemEntity.typeSync(path, followLinks: false);
    if (type != FileSystemEntityType.file) {
      throw const ToolInputException(
        'No baseline: $defaultBaselineName is not a file in the project root. '
        'Create it with: flutter_atlas check --write-baseline',
      );
    }
    final Baseline baseline;
    try {
      baseline = Baseline.load(path);
    } on AtlasException {
      throw const ToolInputException(
        '$defaultBaselineName cannot be read as a baseline. Create it again '
        'with: flutter_atlas check --write-baseline',
      );
    }
    final fresh = Set<Finding>.identity()
      ..addAll(baseline.newFindings(view.findings));
    // [_findings] keeps the order of the view's findings.
    return <Map<String, Object?>>[
      for (var i = 0; i < view.findings.length; i++)
        if (fresh.contains(view.findings[i])) _findings[i],
    ];
  }

  /// Retrieves a single expanded item by [kind] and [id].
  Map<String, Object?> getItem({required String kind, required String id}) {
    final items = _itemsForKind(kind);
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const ToolInputException('Parameter "id" must not be empty.');
    }

    final match = _findMatchingItem(kind, items, trimmedId);
    if (match == null) {
      throw ToolInputException('No $kind item found with id "$trimmedId".');
    }

    final itemCopy = Map<String, Object?>.from(match);
    final related = _buildRelatedContextForItem(kind, itemCopy);
    final involvedFiles = _filesFromItems(<Map<String, Object?>>[itemCopy]);

    final response = <String, Object?>{
      'kind': kind,
      'item': itemCopy,
      if (related.isNotEmpty) 'related': related,
      'truncated': false,
      'stale': _isStale(involvedFiles),
    };
    return _enforceBudgetOnMap(response);
  }

  /// Searches across map and code categories for [query].
  Map<String, Object?> searchMap({
    required String query,
    List<String>? kinds,
    String? area,
    int limit = 30,
    String? cursor,
  }) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      throw const ToolInputException('Parameter "query" must not be empty.');
    }
    final queryLower = trimmed.toLowerCase();
    final areaLower = area?.trim().toLowerCase();

    final searchKinds = (kinds == null || kinds.isEmpty)
        ? const <String>[
            'screens',
            'state',
            'api',
            'storage',
            'models',
            'overlays',
            'packages',
            'files',
            'findings',
            'edges',
            'unresolved',
            'hardcoded_text',
          ]
        : kinds;

    final matches = <Map<String, Object?>>[];
    for (final kind in searchKinds) {
      final categoryItems = _searchableItemsForKind(kind);
      for (final item in categoryItems) {
        if (!_matchesArea(item, areaLower)) continue;
        final matchedField = _findMatchField(item, queryLower);
        if (matchedField != null) {
          matches.add(<String, Object?>{
            'kind': kind,
            if (item['id'] != null) 'id': item['id'],
            'matchField': matchedField,
            'file': item['file'] ?? '',
            if (item['line'] != null) 'line': item['line'],
            'item': _compactSummaryForSearch(kind, item),
          });
        }
      }
    }

    final offset = _parseCursor(cursor, matches.length);
    final clampedLimit = limit.clamp(1, 200);

    return _paginate(
      items: matches,
      offset: offset,
      limit: clampedLimit,
      envelopeBuilder: (page, truncated, nextCursor) => <String, Object?>{
        'query': sanitizeText(trimmed),
        'totalMatched': matches.length,
        'count': page.length,
        'results': page,
        'truncated': truncated,
        'nextCursor': ?nextCursor,
        'stale': _isStale(_filesFromItems(page)),
      },
    );
  }

  /// Returns everything mapped inside a single [file].
  Map<String, Object?> findByFile({required String file, String? cursor}) {
    final safePath = resolveSafeProjectPath(
      projectRoot: projectRoot,
      inputPath: file,
    );
    final relPath = safePath.relativePath;

    final fileIdx = _fileIndexByPath[relPath];
    final fileInfo = fileIdx != null ? _files[fileIdx] : null;

    final importsOut = <Map<String, Object?>>[];
    final importsIn = <Map<String, Object?>>[];
    if (fileIdx != null) {
      for (final targetIdx in _forwardImports[fileIdx]) {
        importsOut.add(<String, Object?>{
          'file': _files[targetIdx]['file'],
          'line': 1,
          if (_files[targetIdx]['area'] != null)
            'area': _files[targetIdx]['area'],
          if (_files[targetIdx]['layer'] != null)
            'layer': _files[targetIdx]['layer'],
        });
      }
      for (final sourceIdx in _reverseImports[fileIdx]) {
        importsIn.add(<String, Object?>{
          'file': _files[sourceIdx]['file'],
          'line': 1,
          if (_files[sourceIdx]['area'] != null)
            'area': _files[sourceIdx]['area'],
          if (_files[sourceIdx]['layer'] != null)
            'layer': _files[sourceIdx]['layer'],
        });
      }
    }

    final classes = _classes
        .where((c) => c['file'] == relPath)
        .toList(growable: false);
    final screens = _screens
        .where((s) => s['file'] == relPath)
        .toList(growable: false);
    final edges = _edges
        .where((e) => e['file'] == relPath)
        .toList(growable: false);
    final stateHolders = _stateHolders
        .where((g) => g['file'] == relPath)
        .toList(growable: false);
    final triggers = _triggers
        .where((t) => t['file'] == relPath)
        .toList(growable: false);
    final reactive = <Map<String, Object?>>[
      for (final list in _reactiveListeners.values)
        for (final item in list)
          if (item['file'] == relPath) item,
    ];
    final apiCalls = _apiCalls
        .where((a) => a['file'] == relPath)
        .toList(growable: false);
    final storageCalls = _storageCalls
        .where((s) => s['file'] == relPath)
        .toList(growable: false);
    final models = _models
        .where((m) => m['file'] == relPath)
        .toList(growable: false);
    final overlays = _overlays
        .where((o) => o['file'] == relPath)
        .toList(growable: false);
    final hardcoded = _hardcodedTexts
        .where((h) => h['file'] == relPath)
        .toList(growable: false);
    final findings = _findings
        .where((f) => f['file'] == relPath)
        .toList(growable: false);
    final unresolved = _unresolved
        .where((u) => u['file'] == relPath)
        .toList(growable: false);

    final stale = _isStale(<String>[relPath]);

    if (cursor != null) {
      return _paginateFindByFileSections(
        file: relPath,
        fileInfo: fileInfo,
        stale: stale,
        cursor: cursor,
        sections: <String, List<Map<String, Object?>>>{
          'classes': classes,
          'screens': screens,
          'navigationEdges': edges,
          'stateHolders': stateHolders,
          'triggers': triggers,
          'reactiveListeners': reactive,
          'apiCalls': apiCalls,
          'storageCalls': storageCalls,
          'models': models,
          'overlays': overlays,
          'hardcodedTexts': hardcoded,
          'findings': findings,
          'unresolved': unresolved,
          'importsOut': importsOut,
          'importsIn': importsIn,
        },
      );
    }

    final full = <String, Object?>{
      'file': relPath,
      'inMap': containsFile(relPath),
      'fileInfo': ?fileInfo,
      'classes': classes,
      'screens': screens,
      'navigationEdges': edges,
      'stateHolders': stateHolders,
      'triggers': triggers,
      'reactiveListeners': reactive,
      'apiCalls': apiCalls,
      'storageCalls': storageCalls,
      'models': models,
      'overlays': overlays,
      'hardcodedTexts': hardcoded,
      'findings': findings,
      'unresolved': unresolved,
      'importsOut': importsOut,
      'importsIn': importsIn,
      'truncated': false,
      'stale': stale,
    };

    if (jsonEncode(full).length <= maxResponseChars) {
      return full;
    }

    return _paginateFindByFileSections(
      file: relPath,
      fileInfo: fileInfo,
      stale: stale,
      cursor: '0',
      sections: <String, List<Map<String, Object?>>>{
        'classes': classes,
        'screens': screens,
        'navigationEdges': edges,
        'stateHolders': stateHolders,
        'triggers': triggers,
        'reactiveListeners': reactive,
        'apiCalls': apiCalls,
        'storageCalls': storageCalls,
        'models': models,
        'overlays': overlays,
        'hardcodedTexts': hardcoded,
        'findings': findings,
        'unresolved': unresolved,
        'importsOut': importsOut,
        'importsIn': importsIn,
      },
    );
  }

  /// Traces links forward and/or backward from a screen, widget, state holder,
  /// or API call.
  Map<String, Object?> traceLinks({
    required String target,
    String kind = 'auto',
    String direction = 'both',
    String? cursor,
  }) {
    final trimmed = target.trim();
    if (trimmed.isEmpty) {
      throw const ToolInputException('Parameter "target" must not be empty.');
    }

    final includeForward = direction == 'both' || direction == 'forward';
    final includeBackward = direction == 'both' || direction == 'backward';

    final resolvedKinds = kind == 'auto'
        ? _detectTraceKinds(trimmed)
        : <String>[kind];

    final forwardFlows = <Map<String, Object?>>[];
    final backwardFlows = <Map<String, Object?>>[];
    final involvedFiles = <String>{};

    for (final k in resolvedKinds) {
      switch (k) {
        case 'screen':
          _traceFromScreen(
            trimmed,
            includeForward: includeForward,
            includeBackward: includeBackward,
            forwardFlows: forwardFlows,
            backwardFlows: backwardFlows,
            involvedFiles: involvedFiles,
          );
        case 'widget':
          _traceFromWidget(
            trimmed,
            includeForward: includeForward,
            includeBackward: includeBackward,
            forwardFlows: forwardFlows,
            backwardFlows: backwardFlows,
            involvedFiles: involvedFiles,
          );
        case 'state':
          _traceFromStateHolder(
            trimmed,
            includeForward: includeForward,
            includeBackward: includeBackward,
            forwardFlows: forwardFlows,
            backwardFlows: backwardFlows,
            involvedFiles: involvedFiles,
          );
        case 'api':
          _traceFromApi(
            trimmed,
            includeForward: includeForward,
            includeBackward: includeBackward,
            forwardFlows: forwardFlows,
            backwardFlows: backwardFlows,
            involvedFiles: involvedFiles,
          );
        default:
          throw ToolInputException('Unsupported trace kind: $k');
      }
    }

    final combined = <Map<String, Object?>>[
      if (includeForward)
        for (final f in forwardFlows)
          <String, Object?>{'direction': 'forward', ...f},
      if (includeBackward)
        for (final b in backwardFlows)
          <String, Object?>{'direction': 'backward', ...b},
    ];

    final offset = _parseCursor(cursor, combined.length);
    return _paginate(
      items: combined,
      offset: offset,
      limit: combined.isEmpty ? 1 : combined.length,
      envelopeBuilder: (page, truncated, nextCursor) => <String, Object?>{
        'target': sanitizeText(trimmed),
        'matchedKinds': resolvedKinds,
        'direction': direction,
        'totalLinks': combined.length,
        'links': page,
        'truncated': truncated,
        'nextCursor': ?nextCursor,
        'stale': _isStale(involvedFiles),
      },
    );
  }

  /// Queries the screen navigation graph, optionally finding the shortest path
  /// between [from] and [to].
  Map<String, Object?> navigationGraph({
    String? from,
    String? to,
    int limit = 80,
    String? cursor,
  }) {
    final allEdges = <Map<String, Object?>>[..._edges, ..._tabEdges];
    final fromTrimmed = from?.trim();
    final toTrimmed = to?.trim();

    if (fromTrimmed != null &&
        fromTrimmed.isNotEmpty &&
        toTrimmed != null &&
        toTrimmed.isNotEmpty) {
      return _shortestNavigationPath(fromTrimmed, toTrimmed, allEdges);
    }

    List<Map<String, Object?>> filteredEdges;
    if (fromTrimmed != null && fromTrimmed.isNotEmpty) {
      filteredEdges = allEdges
          .where((e) => e['fromScreen'] == fromTrimmed)
          .toList(growable: false);
    } else if (toTrimmed != null && toTrimmed.isNotEmpty) {
      filteredEdges = allEdges
          .where((e) => e['toScreen'] == toTrimmed)
          .toList(growable: false);
    } else {
      filteredEdges = allEdges;
    }

    final offset = _parseCursor(cursor, filteredEdges.length);
    final clampedLimit = limit.clamp(1, 200);

    return _paginate(
      items: filteredEdges,
      offset: offset,
      limit: clampedLimit,
      envelopeBuilder: (page, truncated, nextCursor) => <String, Object?>{
        if (fromTrimmed != null && fromTrimmed.isNotEmpty) 'from': fromTrimmed,
        if (toTrimmed != null && toTrimmed.isNotEmpty) 'to': toTrimmed,
        'screenCount': _screens.length,
        'totalEdges': filteredEdges.length,
        'edges': page,
        if (offset == 0 && (fromTrimmed == null || fromTrimmed.isEmpty))
          'externalOpens': _externalOpens,
        if (offset == 0 && (fromTrimmed == null || fromTrimmed.isEmpty))
          'selfLoops': _selfLoops,
        'truncated': truncated,
        'nextCursor': ?nextCursor,
        'stale': _isStale(_filesFromItems(page)),
      },
    );
  }

  Map<String, Object?> _shortestNavigationPath(
    String fromScreen,
    String toScreen,
    List<Map<String, Object?>> allEdges,
  ) {
    final involvedFiles = <String>{};
    for (final s in _screens) {
      if (s['id'] == fromScreen || s['id'] == toScreen) {
        final f = s['file'] as String?;
        if (f != null && f.isNotEmpty) involvedFiles.add(f);
      }
    }

    if (fromScreen == toScreen) {
      return <String, Object?>{
        'from': fromScreen,
        'to': toScreen,
        'reachable': true,
        'pathLength': 0,
        'path': const <Map<String, Object?>>[],
        'truncated': false,
        'stale': _isStale(involvedFiles),
      };
    }

    final adjacency = <String, List<Map<String, Object?>>>{};
    for (final edge in allEdges) {
      final src = edge['fromScreen'] as String? ?? '';
      adjacency.putIfAbsent(src, () => <Map<String, Object?>>[]).add(edge);
    }

    final queue = Queue<String>()..add(fromScreen);
    final visited = <String>{fromScreen};
    final parentEdge = <String, Map<String, Object?>>{};

    var found = false;
    while (queue.isNotEmpty && !found) {
      final current = queue.removeFirst();
      for (final edge in adjacency[current] ?? const <Map<String, Object?>>[]) {
        final next = edge['toScreen'] as String? ?? '';
        if (next.isEmpty || visited.contains(next)) continue;
        visited.add(next);
        parentEdge[next] = edge;
        if (next == toScreen) {
          found = true;
          break;
        }
        queue.add(next);
      }
    }

    if (!found) {
      return <String, Object?>{
        'from': fromScreen,
        'to': toScreen,
        'reachable': false,
        'pathLength': null,
        'path': const <Map<String, Object?>>[],
        'truncated': false,
        'stale': _isStale(involvedFiles),
      };
    }

    final path = <Map<String, Object?>>[];
    var cursor = toScreen;
    while (cursor != fromScreen) {
      final edge = parentEdge[cursor]!;
      path.add(edge);
      final f = edge['file'] as String?;
      if (f != null && f.isNotEmpty) involvedFiles.add(f);
      cursor = edge['fromScreen'] as String;
    }

    final orderedPath = path.reversed.toList(growable: false);
    return _enforceBudgetOnMap(<String, Object?>{
      'from': fromScreen,
      'to': toScreen,
      'reachable': true,
      'pathLength': orderedPath.length,
      'path': orderedPath,
      'truncated': false,
      'stale': _isStale(involvedFiles),
    });
  }

  /// Computes direct and transitive reverse-import users of [file], the nearest
  /// first.
  Map<String, Object?> impactOfFile({
    required String file,
    int maxDepth = 20,
    int limit = 30,
    String? cursor,
  }) {
    final safePath = resolveSafeProjectPath(
      projectRoot: projectRoot,
      inputPath: file,
    );
    final relPath = safePath.relativePath;
    final idx = _fileIndexByPath[relPath];
    if (idx == null) {
      throw ToolInputException(
        'File "$relPath" is not in the scanned code map.',
      );
    }

    final clampedDepth = maxDepth.clamp(1, 50);
    final visited = <int>{idx};
    final queue = Queue<(int, int)>()..add((idx, 0));
    final users = <Map<String, Object?>>[];
    final affectedScreens = <String>{};
    final affectedStateHolders = <String>{};
    final involvedFiles = <String>{relPath};

    while (queue.isNotEmpty) {
      final (currentIdx, depth) = queue.removeFirst();
      if (depth >= clampedDepth) continue;
      for (final userIdx in _reverseImports[currentIdx]) {
        if (visited.add(userIdx)) {
          final userFile = _files[userIdx];
          final userPath = userFile['file'] as String;
          involvedFiles.add(userPath);
          final screenId = userFile['screenId'] as String?;
          if (screenId != null && screenId.isNotEmpty) {
            affectedScreens.add(screenId);
          }
          final stateHolders = userFile['stateHolders'] as List<String>?;
          if (stateHolders != null) {
            affectedStateHolders.addAll(stateHolders);
          }
          users.add(<String, Object?>{
            'file': userPath,
            'line': 1,
            'depth': depth + 1,
            'direct': depth == 0,
            if (userFile['area'] != null) 'area': userFile['area'],
            if (userFile['layer'] != null) 'layer': userFile['layer'],
            'screenId': ?screenId,
            if (stateHolders != null && stateHolders.isNotEmpty)
              'stateHolders': stateHolders,
            if (userFile['importedByTest'] != null)
              'importedByTest': userFile['importedByTest'],
          });
          queue.add((userIdx, depth + 1));
        }
      }
    }

    final directCount = users.where((u) => u['direct'] == true).length;
    final transitiveCount = users.length - directCount;
    final offset = _parseCursor(cursor, users.length);
    final clampedLimit = limit.clamp(1, 200);

    return _paginate(
      items: users,
      offset: offset,
      limit: clampedLimit,
      envelopeBuilder: (page, truncated, nextCursor) => <String, Object?>{
        'file': relPath,
        'line': 1,
        if (_files[idx]['area'] != null) 'area': _files[idx]['area'],
        if (_files[idx]['layer'] != null) 'layer': _files[idx]['layer'],
        'directUsersCount': directCount,
        'transitiveUsersCount': transitiveCount,
        'totalUsersCount': users.length,
        'affectedScreens': affectedScreens.take(_maxAffected).toList(),
        'affectedScreensCount': affectedScreens.length,
        'affectedStateHolders': affectedStateHolders
            .take(_maxAffected)
            .toList(),
        'affectedStateHoldersCount': affectedStateHolders.length,
        'users': page,
        'truncated': truncated,
        'nextCursor': ?nextCursor,
        'stale': _isStale(involvedFiles),
      },
    );
  }

  /// Returns per-category coverage and unresolved items.
  Map<String, Object?> listGaps({int limit = 50, String? cursor}) {
    final offset = _parseCursor(cursor, _unresolved.length);
    final clampedLimit = limit.clamp(1, 200);

    final rawViolations = readMapList(atlas.code, 'viol');
    final violations = <Map<String, Object?>>[
      for (final v in rawViolations)
        <String, Object?>{
          if (readString(v, 'a') != null) 'from': readString(v, 'a'),
          if (readString(v, 'b') != null) 'to': readString(v, 'b'),
          if (readString(v, 'w') != null) 'what': readString(v, 'w'),
        },
    ];

    final hasMoreUnread =
        offset == 0 && atlas.meta.unreadFiles.length > _maxUnreadFiles;
    final response = _paginate(
      items: _unresolved,
      offset: offset,
      limit: clampedLimit,
      envelopeBuilder: (page, truncated, nextCursor) => <String, Object?>{
        'coverage': _expandCoverage(),
        'totalUnresolved': _unresolved.length,
        'count': page.length,
        'unresolved': page,
        if (offset == 0) ...<String, Object?>{
          if (atlas.meta.unreadFiles.isNotEmpty) ...{
            'totalUnreadFiles': atlas.meta.unreadFiles.length,
            'unreadFiles': _unreadFiles(),
          },
          if (atlas.code['fc'] != null)
            'importCycleSizes': sanitizeJsonValue(atlas.code['fc']),
          if (atlas.code['ac'] != null)
            'areaCycles': sanitizeJsonValue(atlas.code['ac']),
          if (violations.isNotEmpty) 'layerViolations': violations,
        },
        'truncated': truncated || hasMoreUnread,
        'nextCursor': ?nextCursor,
        'stale': _isStale(
          page.isEmpty
              ? const <String>[]
              : [
                  ..._filesFromItems(page),
                  for (final file in atlas.meta.unreadFiles) file.file,
                ],
        ),
      },
    );
    // Paging shortens the unresolved items only.
    return _enforceBudgetOnMap(response);
  }

  /// Reads up to 40 lines of source around [file]:[line] for files inside the
  /// project that are present in the map, with secret redaction and sanitization.
  Map<String, Object?> getEvidence({
    required String file,
    required int line,
    int contextLines = 10,
  }) {
    if (line < 1) {
      throw const ToolInputException('Parameter "line" must be >= 1.');
    }

    final safePath = resolveSafeProjectPath(
      projectRoot: projectRoot,
      inputPath: file,
      mustExist: true,
    );
    final relPath = safePath.relativePath;

    if (!containsFile(relPath)) {
      throw ToolInputException(
        'File "$relPath" is not in the scanned map. Evidence can only be '
        'read for files recorded in the map.',
      );
    }

    final clampedContext = contextLines.clamp(0, 19);
    final allLines = File(safePath.absolutePath).readAsLinesSync();
    if (allLines.isEmpty) {
      return <String, Object?>{
        'file': relPath,
        'targetLine': line,
        'startLine': 0,
        'endLine': 0,
        'totalFileLines': 0,
        'lines': const <Map<String, Object?>>[],
        'truncated': false,
        'stale': isMapStaleForFiles(atlas, projectRoot, <String>[relPath]),
      };
    }

    final clampedTarget = line.clamp(1, allLines.length);
    var start = math.max(1, clampedTarget - clampedContext);
    var end = math.min(allLines.length, clampedTarget + clampedContext);
    if (end - start + 1 > 40) {
      end = start + 39;
    }

    final extracted = <Map<String, Object?>>[];
    final redactedLines = redactSecretLines(allLines);
    for (var ln = start; ln <= end; ln++) {
      final sanitized = sanitizeText(
        redactedLines[ln - 1],
        maxLength: maxEvidenceLineLength,
        singleLine: false,
      );
      extracted.add(<String, Object?>{'line': ln, 'text': sanitized});
    }

    final stale = isMapStaleForFiles(atlas, projectRoot, <String>[relPath]);
    final envelope = <String, Object?>{
      'file': relPath,
      'targetLine': clampedTarget,
      'startLine': start,
      'endLine': end,
      'totalFileLines': allLines.length,
      'lines': extracted,
      'truncated': false,
      'stale': stale,
    };

    if (jsonEncode(envelope).length <= maxResponseChars) {
      return envelope;
    }

    while (extracted.length > 1 &&
        jsonEncode(envelope).length > maxResponseChars) {
      extracted.removeLast();
      envelope['endLine'] = extracted.last['line'];
      envelope['truncated'] = true;
    }
    return envelope;
  }

  /// Paginates persisted notes from [NotesStore].
  Map<String, Object?> listNotes({
    required NotesStore store,
    String? targetKind,
    String? targetId,
    String? file,
    int limit = 50,
    String? cursor,
  }) {
    String? safeFileFilter;
    if (file != null && file.trim().isNotEmpty) {
      safeFileFilter = resolveSafeProjectPath(
        projectRoot: projectRoot,
        inputPath: file.trim(),
      ).relativePath;
    }

    final allNotes = store.readAll();
    final filtered = <Map<String, Object?>>[];
    for (final note in allNotes) {
      if (targetKind != null &&
          targetKind.trim().isNotEmpty &&
          note.targetKind != targetKind.trim()) {
        continue;
      }
      if (targetId != null &&
          targetId.trim().isNotEmpty &&
          note.targetId != targetId.trim()) {
        continue;
      }
      if (safeFileFilter != null && note.file != safeFileFilter) {
        continue;
      }
      filtered.add(note.toJson());
    }

    final offset = _parseCursor(cursor, filtered.length);
    final clampedLimit = limit.clamp(1, 200);

    return _paginate(
      items: filtered,
      offset: offset,
      limit: clampedLimit,
      envelopeBuilder: (page, truncated, nextCursor) => <String, Object?>{
        'total': filtered.length,
        'count': page.length,
        'notes': page,
        'truncated': truncated,
        'nextCursor': ?nextCursor,
        'stale': _isStale(_filesFromItems(page)),
      },
    );
  }

  Map<String, Object?> _expandCoverage() {
    final rawCov = view.map['cov'];
    if (rawCov is! Map) {
      return const <String, Object?>{};
    }
    final out = <String, Object?>{};
    for (final entry in rawCov.entries) {
      final key = sanitizeText(entry.key.toString());
      final val = entry.value;
      if (val is List && val.length >= 2) {
        final total = val[0] is num ? (val[0] as num).toInt() : 0;
        final resolved = val[1] is num ? (val[1] as num).toInt() : 0;
        out[key] = <String, Object?>{
          'resolved': resolved,
          'total': total,
          if ((view.coverage[key]?.byOverride ?? 0) > 0)
            'byOverride': view.coverage[key]!.byOverride,
        };
      } else if (val is num) {
        out[key] = <String, Object?>{'total': val.toInt()};
      }
    }
    return out;
  }

  List<Map<String, Object?>> _itemsForKind(String kind) {
    switch (kind) {
      case 'screens':
        return _screens;
      case 'state':
        return _stateHolders;
      case 'api':
        return _apiCalls;
      case 'storage':
        return _storageCalls;
      case 'models':
        return _models;
      case 'overlays':
        return _overlays;
      case 'packages':
        return _packages;
      case 'files':
        return _files;
      case 'findings':
        return _findings;
      default:
        throw ToolInputException(
          'Unknown kind "$kind". Expected one of: screens, state, api, '
          'storage, models, overlays, packages, files, findings.',
        );
    }
  }

  List<Map<String, Object?>> _searchableItemsForKind(String kind) {
    switch (kind) {
      case 'edges':
        return _edges;
      case 'unresolved':
        return _unresolved;
      case 'hardcoded_text':
        return _hardcodedTexts;
      default:
        return _itemsForKind(kind);
    }
  }

  bool _matchesArea(Map<String, Object?> item, String? areaLower) {
    if (areaLower == null || areaLower.isEmpty) return true;
    final itemArea = (item['area'] as String?)?.toLowerCase();
    if (itemArea != null) {
      return itemArea == areaLower;
    }
    final file = item['file'] as String?;
    if (file == null) return false;
    return _fileArea[file]?.toLowerCase() == areaLower;
  }

  bool _matchesText(Map<String, Object?> item, String? textLower) {
    if (textLower == null || textLower.isEmpty) return true;
    return _findMatchField(item, textLower) != null;
  }

  String? _findMatchField(
    Object? value,
    String queryLower, [
    String path = '',
  ]) {
    if (value is String) {
      return value.toLowerCase().contains(queryLower) ? path : null;
    }
    if (value is List) {
      for (final item in value) {
        final found = _findMatchField(item, queryLower, path);
        if (found != null) return found;
      }
      return null;
    }
    if (value is Map) {
      for (final entry in value.entries) {
        final key = entry.key.toString();
        final found = _findMatchField(entry.value, queryLower, key);
        if (found != null) return found;
      }
    }
    return null;
  }

  Map<String, Object?> _compactSummaryForSearch(
    String kind,
    Map<String, Object?> item,
  ) {
    switch (kind) {
      case 'screens':
        return <String, Object?>{
          'id': item['id'],
          if (item['route'] != null) 'route': item['route'],
          if (item['kind'] != null) 'kind': item['kind'],
          if (item['area'] != null) 'area': item['area'],
          'file': item['file'],
          if (item['line'] != null) 'line': item['line'],
          if (item['source'] != null) 'source': item['source'],
          if (item['overrideReason'] != null)
            'overrideReason': item['overrideReason'],
        };
      case 'state':
        return <String, Object?>{
          'id': item['id'],
          'name': item['name'],
          if (item['kind'] != null) 'kind': item['kind'],
          if (item['area'] != null) 'area': item['area'],
          'file': item['file'],
          if (item['line'] != null) 'line': item['line'],
        };
      default:
        return item;
    }
  }

  Map<String, Object?>? _findMatchingItem(
    String kind,
    List<Map<String, Object?>> items,
    String id,
  ) {
    for (final item in items) {
      if (item['id'] == id) return item;
    }
    for (final item in items) {
      if (item['name'] == id || item['file'] == id || item['url'] == id) {
        return item;
      }
      final file = item['file'] as String?;
      final line = item['line'] as int?;
      if (file != null && line != null && '$file:$line' == id) {
        return item;
      }
      if (kind == 'findings' && item['rule'] == id) {
        return item;
      }
      if (kind == 'storage' && item['key'] == id) {
        return item;
      }
      if (kind == 'api') {
        final cls = item['className'] as String?;
        final method = item['method'] as String?;
        if (cls != null && method != null && '$cls.$method' == id) {
          return item;
        }
      }
    }
    return null;
  }

  Map<String, Object?> _buildRelatedContextForItem(
    String kind,
    Map<String, Object?> item,
  ) {
    if (kind == 'screens') {
      final id = item['id'] as String? ?? '';
      return <String, Object?>{
        'outgoingEdges': _edges
            .where((e) => e['fromScreen'] == id)
            .toList(growable: false),
        'incomingEdges': _edges
            .where((e) => e['toScreen'] == id)
            .toList(growable: false),
        'triggers': _triggers
            .where((t) => t['screen'] == id)
            .toList(growable: false),
      };
    }
    if (kind == 'state') {
      final name = item['name'] as String? ?? '';
      final states = (item['states'] as List<String>?) ?? const <String>[];
      return <String, Object?>{
        'triggers': _triggers
            .where((t) => t['stateHolder'] == name)
            .toList(growable: false),
        'reactiveListeners': <Map<String, Object?>>[
          for (final st in states) ...?_reactiveListeners[st],
        ],
      };
    }
    return const <String, Object?>{};
  }

  /// The state holder with this class name or provider name.
  Map<String, Object?>? _stateHolderCalled(String name) {
    for (final holder in _stateHolders) {
      if (holder['name'] == name || holder['provider'] == name) return holder;
    }
    return null;
  }

  List<String> _detectTraceKinds(String target) {
    final matched = <String>[];
    if (_screens.any((s) => s['id'] == target)) {
      matched.add('screen');
    }
    if (_stateHolderCalled(target) != null) {
      matched.add('state');
    }
    if (_apisCalled(target).isNotEmpty) {
      matched.add('api');
    }
    if (_triggers.any((t) => t['widget'] == target) ||
        _edges.any((e) => e['widget'] == target) ||
        _screens.any((s) {
          final parts = s['widgets'] as List<String>?;
          return parts != null && parts.contains(target);
        })) {
      matched.add('widget');
    }
    return matched.isEmpty
        ? const <String>['screen', 'widget', 'state', 'api']
        : matched;
  }

  bool _apiMatchesTarget(Map<String, Object?> api, String target) {
    final id = api['id'] as String? ?? '';
    final url = api['url'] as String? ?? '';
    final verb = api['verb'] as String? ?? '';
    final cls = api['className'] as String? ?? '';
    final method = api['method'] as String? ?? '';
    final file = api['file'] as String? ?? '';
    final line = api['line'] as int?;
    return id == target ||
        url == target ||
        '$verb $url'.trim() == target ||
        '$cls.$method' == target ||
        method == target ||
        (line != null && '$file:$line' == target);
  }

  /// The requests [target] names, or else those whose address contains it.
  List<Map<String, Object?>> _apisCalled(String target) {
    final named = [
      for (final api in _apiCalls)
        if (_apiMatchesTarget(api, target)) api,
    ];
    if (named.isNotEmpty || !target.contains('/')) return named;
    return [
      for (final api in _apiCalls)
        if ((api['id'] as String? ?? '').contains(target)) api,
    ];
  }

  void _traceFromScreen(
    String screenId, {
    required bool includeForward,
    required bool includeBackward,
    required List<Map<String, Object?>> forwardFlows,
    required List<Map<String, Object?>> backwardFlows,
    required Set<String> involvedFiles,
  }) {
    final matchingScreens = _screens.where((s) => s['id'] == screenId);
    for (final s in matchingScreens) {
      final f = s['file'] as String? ?? '';
      if (f.isNotEmpty) involvedFiles.add(f);
    }

    if (includeForward) {
      for (final trig in _triggers) {
        if (trig['screen'] == screenId) {
          _collectFilesFromMap(trig, involvedFiles);
          forwardFlows.add(<String, Object?>{
            'kind': 'trigger_flow',
            'screen': screenId,
            'trigger': trig,
            'file': trig['file'],
            if (trig['line'] != null) 'line': trig['line'],
          });
        }
      }
      for (final edge in _edges) {
        if (edge['fromScreen'] == screenId) {
          final f = edge['file'] as String? ?? '';
          if (f.isNotEmpty) involvedFiles.add(f);
          forwardFlows.add(<String, Object?>{
            'kind': 'navigation_edge',
            ...edge,
          });
        }
      }
    }

    if (includeBackward) {
      for (final edge in _edges) {
        if (edge['toScreen'] == screenId) {
          final f = edge['file'] as String? ?? '';
          if (f.isNotEmpty) involvedFiles.add(f);
          backwardFlows.add(<String, Object?>{
            'kind': 'navigation_edge',
            ...edge,
          });
        }
      }
      for (final ext in _externalOpens) {
        if (ext['toScreen'] == screenId) {
          final f = ext['file'] as String? ?? '';
          if (f.isNotEmpty) involvedFiles.add(f);
          backwardFlows.add(<String, Object?>{'kind': 'external_open', ...ext});
        }
      }
    }
  }

  void _traceFromWidget(
    String widgetName, {
    required bool includeForward,
    required bool includeBackward,
    required List<Map<String, Object?>> forwardFlows,
    required List<Map<String, Object?>> backwardFlows,
    required Set<String> involvedFiles,
  }) {
    if (includeForward) {
      for (final trig in _triggers) {
        final callback = trig['callback'] as String? ?? '';
        if (trig['widget'] == widgetName ||
            callback.startsWith('$widgetName.')) {
          _collectFilesFromMap(trig, involvedFiles);
          forwardFlows.add(<String, Object?>{
            'kind': 'trigger_flow',
            'widget': widgetName,
            'trigger': trig,
            'file': trig['file'],
            if (trig['line'] != null) 'line': trig['line'],
          });
        }
      }
      for (final edge in _edges) {
        final callback = edge['callback'] as String? ?? '';
        if (edge['widget'] == widgetName ||
            callback.startsWith('$widgetName.')) {
          final f = edge['file'] as String? ?? '';
          if (f.isNotEmpty) involvedFiles.add(f);
          forwardFlows.add(<String, Object?>{
            'kind': 'navigation_edge',
            ...edge,
          });
        }
      }
    }

    if (includeBackward) {
      for (final screen in _screens) {
        final parts = screen['widgets'] as List<String>?;
        final usedByTrigger = _triggers.any(
          (t) => t['screen'] == screen['id'] && t['widget'] == widgetName,
        );
        if ((parts != null && parts.contains(widgetName)) || usedByTrigger) {
          final f = screen['file'] as String? ?? '';
          if (f.isNotEmpty) involvedFiles.add(f);
          backwardFlows.add(<String, Object?>{
            'kind': 'used_in_screen',
            'screen': screen['id'],
            'widget': widgetName,
            'file': f,
            if (screen['line'] != null) 'line': screen['line'],
          });
        }
      }
    }
  }

  void _traceFromStateHolder(
    String stateHolderName, {
    required bool includeForward,
    required bool includeBackward,
    required List<Map<String, Object?>> forwardFlows,
    required List<Map<String, Object?>> backwardFlows,
    required Set<String> involvedFiles,
  }) {
    final holder =
        _stateHolderCalled(stateHolderName) ?? const <String, Object?>{};
    // Screens and triggers name a Riverpod holder by its provider.
    final names = <Object?>{
      stateHolderName,
      ?holder['name'],
      ?holder['provider'],
    };
    if (holder.isNotEmpty) {
      final f = holder['file'] as String? ?? '';
      if (f.isNotEmpty) involvedFiles.add(f);
    }

    if (includeForward) {
      for (final trig in _triggers) {
        if (names.contains(trig['stateHolder'])) {
          _collectFilesFromMap(trig, involvedFiles);
          forwardFlows.add(<String, Object?>{
            'kind': 'state_to_effects',
            'stateHolder': stateHolderName,
            if (trig['event'] != null) 'event': trig['event'],
            if (trig['method'] != null) 'method': trig['method'],
            if (trig['trace'] != null) 'trace': trig['trace'],
            'file': trig['file'],
            if (trig['line'] != null) 'line': trig['line'],
          });
        }
      }

      final states = (holder['states'] as List<String>?) ?? const <String>[];
      for (final st in states) {
        for (final listener
            in _reactiveListeners[st] ?? const <Map<String, Object?>>[]) {
          final f = listener['file'] as String? ?? '';
          if (f.isNotEmpty) involvedFiles.add(f);
          forwardFlows.add(<String, Object?>{
            'kind': 'reactive_listener',
            ...listener,
          });
        }
      }
    }

    if (includeBackward) {
      for (final trig in _triggers) {
        if (names.contains(trig['stateHolder'])) {
          _collectFilesFromMap(trig, involvedFiles);
          backwardFlows.add(<String, Object?>{
            'kind': 'triggered_by_ui',
            if (trig['screen'] != null) 'screen': trig['screen'],
            if (trig['widget'] != null) 'widget': trig['widget'],
            if (trig['callback'] != null) 'callback': trig['callback'],
            if (trig['label'] != null) 'label': trig['label'],
            if (trig['event'] != null) 'event': trig['event'],
            if (trig['method'] != null) 'method': trig['method'],
            'file': trig['file'],
            if (trig['line'] != null) 'line': trig['line'],
          });
        }
      }
      for (final screen in _screens) {
        final logic = screen['stateHolders'] as List<String>?;
        if (logic != null && logic.any(names.contains)) {
          final f = screen['file'] as String? ?? '';
          if (f.isNotEmpty) involvedFiles.add(f);
          backwardFlows.add(<String, Object?>{
            'kind': 'screen_uses_state',
            'screen': screen['id'],
            'stateHolder': stateHolderName,
            'file': f,
            if (screen['line'] != null) 'line': screen['line'],
          });
        }
      }
    }
  }

  void _traceFromApi(
    String target, {
    required bool includeForward,
    required bool includeBackward,
    required List<Map<String, Object?>> forwardFlows,
    required List<Map<String, Object?>> backwardFlows,
    required Set<String> involvedFiles,
  }) {
    final matchingApis = _apisCalled(target);

    if (includeForward) {
      for (final api in matchingApis) {
        final f = api['file'] as String? ?? '';
        if (f.isNotEmpty) involvedFiles.add(f);
        final request = _modelShape(api['requestModel'], involvedFiles);
        final response = _modelShape(api['responseModel'], involvedFiles);
        forwardFlows.add(<String, Object?>{
          'kind': 'api_endpoint',
          ...api,
          'request': ?request,
          'response': ?response,
        });
      }
    }

    if (includeBackward) {
      final names = {
        target,
        for (final api in matchingApis) '${api['verb']} ${api['url']}',
      };
      for (final trig in _triggers) {
        final trace = trig['trace'];
        if (trace is Map<String, Object?> &&
            names.any((name) => _traceReachesApi(trace, name))) {
          _collectFilesFromMap(trig, involvedFiles);
          backwardFlows.add(<String, Object?>{
            'kind': 'ui_to_api',
            if (trig['screen'] != null) 'screen': trig['screen'],
            if (trig['widget'] != null) 'widget': trig['widget'],
            if (trig['callback'] != null) 'callback': trig['callback'],
            if (trig['label'] != null) 'label': trig['label'],
            if (trig['stateHolder'] != null) 'stateHolder': trig['stateHolder'],
            if (trig['event'] != null) 'event': trig['event'],
            if (trig['method'] != null) 'method': trig['method'],
            'trace': trace,
            'file': trig['file'],
            if (trig['line'] != null) 'line': trig['line'],
          });
        }
      }
      final traced = {for (final flow in backwardFlows) flow['stateHolder']};
      for (final api in matchingApis) {
        backwardFlows.addAll(_startsOf(api, traced, involvedFiles));
      }
    }
  }

  /// What starts the request [api], and the screens it is on. State holders in
  /// [traced] are left out: their buttons are listed already.
  Iterable<Map<String, Object?>> _startsOf(
    Map<String, Object?> api,
    Set<Object?> traced,
    Set<String> involvedFiles,
  ) sync* {
    for (final use in _apiUses[api['id']] ?? const <Map<String, Object?>>[]) {
      final startedIn = use['startedIn']! as String;
      if (traced.contains(startedIn)) continue;
      involvedFiles.add(use['file']! as String);
      final screens = _screensWith(startedIn);
      yield <String, Object?>{
        'kind': 'starts_request',
        'api': api['id'],
        ...use,
        if (screens.isNotEmpty)
          'screens': screens.take(_maxScreensPerStart).toList(),
        if (screens.length > _maxScreensPerStart)
          'screensCount': screens.length,
      };
    }
  }

  static const int _maxScreensPerStart = 6;

  /// The screens that show the widget, or use the state holder, named [name].
  List<String> _screensWith(String name) {
    final provider = _stateHolderCalled(name)?['provider'];
    final names = {name, '${name}Provider', ?provider};
    return [
      for (final screen in _screens)
        if (names.contains(screen['id']) ||
            ((screen['widgets'] as List<String>?) ?? const <String>[]).any(
              names.contains,
            ) ||
            ((screen['stateHolders'] as List<String>?) ?? const <String>[]).any(
              names.contains,
            ))
          screen['id']! as String,
    ];
  }

  /// Where the model named by [type] (also `List<Order>?`) is declared and
  /// what it holds, or null when the map has no such model.
  Map<String, Object?>? _modelShape(Object? type, Set<String> involvedFiles) {
    if (type is! String) return null;
    var name = type.replaceAll('?', '');
    while (name.startsWith('List<') && name.endsWith('>')) {
      name = name.substring('List<'.length, name.length - 1);
    }
    final model = _models.where((m) => m['name'] == name).firstOrNull;
    if (model == null) return null;
    involvedFiles.add(model['file']! as String);
    return <String, Object?>{
      'model': name,
      'file': model['file'],
      if (model['line'] != null) 'line': model['line'],
      'fields': model['fields'] ?? const <Map<String, Object?>>[],
    };
  }

  bool _traceReachesApi(Map<String, Object?> node, String target) {
    final apiCall = node['apiCall'];
    if (apiCall is Map<String, Object?> && _apiMatchesTarget(apiCall, target)) {
      return true;
    }
    final steps = node['steps'];
    if (steps is List) {
      for (final step in steps) {
        if (step is Map<String, Object?> && _traceReachesApi(step, target)) {
          return true;
        }
      }
    }
    return false;
  }

  Map<String, Object?> _paginateFindByFileSections({
    required String file,
    required Map<String, Object?>? fileInfo,
    required bool stale,
    required String cursor,
    required Map<String, List<Map<String, Object?>>> sections,
  }) {
    final flattened = <Map<String, Object?>>[];
    for (final entry in sections.entries) {
      for (final item in entry.value) {
        flattened.add(<String, Object?>{'section': entry.key, ...item});
      }
    }
    final offset = _parseCursor(cursor, flattened.length);
    return _paginate(
      items: flattened,
      offset: offset,
      limit: flattened.isEmpty ? 1 : flattened.length,
      envelopeBuilder: (page, truncated, nextCursor) => <String, Object?>{
        'file': file,
        'inMap': containsFile(file),
        if (offset == 0 && fileInfo != null) 'fileInfo': fileInfo,
        'totalEntries': flattened.length,
        'entries': page,
        'truncated': truncated,
        'nextCursor': ?nextCursor,
        'stale': stale,
      },
    );
  }

  Map<String, Object?> _paginate({
    required List<Map<String, Object?>> items,
    required int offset,
    required int limit,
    required Map<String, Object?> Function(
      List<Map<String, Object?>> page,
      bool truncated,
      String? nextCursor,
    )
    envelopeBuilder,
  }) {
    final page = <Map<String, Object?>>[];
    final maxEnd = math.min(items.length, offset + limit);
    var estimatedLength = 256;

    for (var i = offset; i < maxEnd; i++) {
      final candidate = items[i];
      final itemJsonLen = jsonEncode(candidate).length + 1;
      if (page.isNotEmpty &&
          estimatedLength + itemJsonLen > _targetPackedChars) {
        break;
      }
      page.add(candidate);
      estimatedLength += itemJsonLen;

      if (estimatedLength > _targetPackedChars - 512) {
        final hasMore = (offset + page.length) < items.length;
        final nextCursor = hasMore ? '${offset + page.length}' : null;
        final encoded = jsonEncode(envelopeBuilder(page, hasMore, nextCursor));
        if (encoded.length > maxResponseChars) {
          if (page.length > 1) {
            page.removeLast();
            break;
          }
          page[0] = _shrinkOversizedItem(page[0]);
          break;
        }
      }
    }

    // Final exact verification pass to guarantee `<= maxResponseChars`.
    while (page.isNotEmpty) {
      final hasMore = (offset + page.length) < items.length;
      final nextCursor = hasMore ? '${offset + page.length}' : null;
      final envelope = envelopeBuilder(page, hasMore, nextCursor);
      if (jsonEncode(envelope).length <= maxResponseChars) {
        return envelope;
      }
      if (page.length == 1) {
        page[0] = _shrinkOversizedItem(page[0]);
        final shrunkEnvelope = envelopeBuilder(page, hasMore, nextCursor);
        if (jsonEncode(shrunkEnvelope).length <= maxResponseChars) {
          return shrunkEnvelope;
        }
        return _enforceBudgetOnMap(shrunkEnvelope);
      }
      page.removeLast();
    }

    final hasMore = offset < items.length;
    return envelopeBuilder(page, hasMore, hasMore ? '$offset' : null);
  }

  Map<String, Object?> _shrinkOversizedItem(Map<String, Object?> item) {
    final copy = Map<String, Object?>.from(item);
    String? longestListKey;
    var longestLen = 0;
    for (final entry in copy.entries) {
      if (entry.value is List && (entry.value as List).length > longestLen) {
        longestLen = (entry.value as List).length;
        longestListKey = entry.key;
      }
    }
    if (longestListKey != null && longestLen > 0) {
      final list = copy[longestListKey] as List;
      final nextLen = longestLen > 1 ? longestLen ~/ 2 : 0;
      copy[longestListKey] = list.sublist(0, nextLen);
      copy['${longestListKey}Truncated'] = true;
      copy['itemTruncated'] = true;
      return copy;
    }

    String? largestMapKey;
    var largestMapLen = 0;
    for (final entry in copy.entries) {
      if (entry.value is Map<String, Object?>) {
        final len = jsonEncode(entry.value).length;
        if (len > largestMapLen) {
          largestMapLen = len;
          largestMapKey = entry.key;
        }
      }
    }
    if (largestMapKey != null && largestMapLen > 200) {
      final shrunk = _shrinkOversizedItem(
        copy[largestMapKey]! as Map<String, Object?>,
      );
      if (jsonEncode(shrunk).length < largestMapLen) {
        copy[largestMapKey] = shrunk;
        copy['itemTruncated'] = true;
      }
    }
    return copy;
  }

  Map<String, Object?> _enforceBudgetOnMap(Map<String, Object?> input) {
    var currentLen = jsonEncode(input).length;
    if (currentLen <= maxResponseChars) {
      return input;
    }
    final copy = Map<String, Object?>.from(input);
    copy['truncated'] = true;

    while (currentLen > maxResponseChars) {
      String? longestListKey;
      var longestLen = 0;
      for (final entry in copy.entries) {
        if (entry.value is List && (entry.value as List).length > longestLen) {
          longestLen = (entry.value as List).length;
          longestListKey = entry.key;
        }
      }
      if (longestListKey != null && longestLen > 0) {
        final list = copy[longestListKey] as List;
        final nextLen = longestLen > 1 ? longestLen ~/ 2 : 0;
        copy[longestListKey] = list.sublist(0, nextLen);
      } else {
        String? largestMapKey;
        var largestMapLen = 0;
        for (final entry in copy.entries) {
          if (entry.value is Map<String, Object?>) {
            final len = jsonEncode(entry.value).length;
            if (len > largestMapLen) {
              largestMapLen = len;
              largestMapKey = entry.key;
            }
          }
        }
        if (largestMapKey == null || largestMapLen <= 200) {
          break;
        }
        copy[largestMapKey] = _shrinkOversizedItem(
          copy[largestMapKey]! as Map<String, Object?>,
        );
      }

      final nextLen = jsonEncode(copy).length;
      if (nextLen >= currentLen) {
        break;
      }
      currentLen = nextLen;
    }
    return copy;
  }

  int _parseCursor(String? cursor, int totalLength) {
    if (cursor == null || cursor.trim().isEmpty) {
      return 0;
    }
    final parsed = int.tryParse(cursor.trim());
    if (parsed == null || parsed < 0) {
      throw ToolInputException('Invalid cursor "$cursor".');
    }
    if (parsed > totalLength) {
      return totalLength;
    }
    return parsed;
  }

  Iterable<String> _filesFromItems(List<Map<String, Object?>> items) sync* {
    for (final item in items) {
      final f = item['file'] as String?;
      if (f != null && f.isNotEmpty) {
        yield f;
      }
    }
  }

  void _collectFilesFromMap(Object? value, Set<String> out) {
    if (value is Map) {
      final f = value['file'];
      if (f is String && f.isNotEmpty) {
        out.add(f);
      }
      for (final v in value.values) {
        _collectFilesFromMap(v, out);
      }
    } else if (value is List) {
      for (final item in value) {
        _collectFilesFromMap(item, out);
      }
    }
  }
}
