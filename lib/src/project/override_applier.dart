/// Applies the overrides of a project to a copy of its map.
library;

import '../atlas.dart';
import 'count_query.dart';
import 'evidence_check.dart';
import 'overrides.dart';
import 'project_problem.dart';

/// An entry that no longer matches the source and was therefore not applied.
class StaleEntry {
  const StaleEntry({
    required this.file,
    required this.entry,
    required this.reason,
    required this.message,
  });

  /// The project file that holds the entry.
  final String file;

  /// Where it is there, such as `edges[2]`.
  final String entry;

  /// The reason the entry gives.
  final String reason;

  /// Why it is stale.
  final String message;

  Map<String, Object?> toJson() => {
    'file': file,
    'entry': entry,
    'reason': reason,
    'message': message,
  };
}

/// Copies only what it changes of a map, so the original stays as it is.
class _MapDraft {
  _MapDraft(Map<String, Object?> source) : map = Map.of(source);

  final Map<String, Object?> map;
  final Set<String> _copied = {};

  /// A list of [map] that may be changed. Its items are still shared.
  List<Object?> list(String key) {
    if (_copied.add(key)) {
      map[key] = List<Object?>.of(map[key] as List<Object?>? ?? const []);
    }
    return map[key]! as List<Object?>;
  }

  final Set<Map<String, Object?>> _own = Set.identity();

  List<Object?> read(String key) => map[key] as List<Object?>? ?? const [];

  /// Item [index] of list [key], copied the first time so it may be changed.
  Map<String, Object?> change(String key, int index) {
    final items = list(key);
    final item = items[index]! as Map<String, Object?>;
    if (_own.contains(item)) return item;
    final copy = Map<String, Object?>.of(item);
    _own.add(copy);
    items[index] = copy;
    return copy;
  }
}

/// Applies [Overrides] one entry at a time. Use once.
class OverrideApplier {
  OverrideApplier({
    required this.atlas,
    required this.checker,
    required this.file,
    required this.problems,
  }) : _draft = _MapDraft(atlas.map);

  final Atlas atlas;
  final EvidenceChecker checker;

  /// The overrides file, for problems.
  final String file;
  final List<ProjectProblem> problems;
  final _MapDraft _draft;

  final List<StaleEntry> stale = [];
  var applied = 0;
  var invalid = 0;

  /// Unresolved navigations that were answered.
  var resolvedEdges = 0;

  /// Unresolved requests that were answered.
  var resolvedApi = 0;

  /// Lines, as `file:line`, whose unresolved navigation is answered.
  final Set<String> _answeredLines = {};

  /// Edges added here, to find entries written twice.
  final Set<(String, String, String, int)> _addedEdges = {};

  /// Requests answered here, as `file:line method path`.
  final Set<String> _answeredRequests = {};

  /// Fields set here, to find entries that disagree.
  final Set<(Map<String, Object?>, String)> _setFields = {};

  /// The map with every usable entry applied.
  Map<String, Object?> apply(Overrides overrides) {
    for (final entry in overrides.edges) {
      _withEvidence(entry, (line) => _edge(entry, line));
    }
    // Requests are resolved first, so their paths can then be described.
    for (final action in [OverrideAction.resolve, OverrideAction.enrich]) {
      for (final entry in overrides.api.where((e) => e.action == action)) {
        _withEvidence(
          entry,
          (line) => action == OverrideAction.resolve
              ? _resolveRequest(entry, line)
              : _describeRequest(entry, line),
        );
      }
    }
    for (final entry in overrides.screens) {
      _withEvidence(entry, (line) => _screen(entry, line));
    }
    if (_draft.map['unres'] case final List<Object?> left when left.isEmpty) {
      _draft.map.remove('unres');
    }
    return _draft.map;
  }

  void _withEvidence(OverrideEntry entry, void Function(int line) apply) {
    final check = checker.check(entry.evidence);
    switch (check.state) {
      case EvidenceState.invalid:
        _reject(entry, check.message!);
      case EvidenceState.stale:
        stale.add(
          StaleEntry(
            file: file,
            entry: entry.field,
            reason: entry.reason,
            message: check.message!,
          ),
        );
        _warn(entry, 'stale, not applied: ${check.message}', check.line);
      case EvidenceState.valid || EvidenceState.moved:
        if (check.message != null) _warn(entry, check.message!, check.line);
        apply(check.line);
    }
  }

  void _reject(OverrideEntry entry, String message) {
    invalid++;
    problems.add(ProjectProblem.error(file, message, entry: entry.field));
  }

  void _warn(OverrideEntry entry, String message, [int? line]) => problems.add(
    ProjectProblem.warning(file, message, entry: entry.field, line: line),
  );

  Map<String, Object?> _source(OverrideEntry entry, int line) => {
    'kind': 'override',
    'file': entry.evidence.file,
    'line': line,
    'reason': entry.reason,
  };

  bool _isAt(Object? item, String path, int line) =>
      item is Map && item['f'] == path && item['l'] == line;

  Set<Object?> get _screenIds => {
    for (final screen in _draft.read('screens'))
      (screen! as Map<String, Object?>)['id'],
  };

  void _edge(EdgeOverride entry, int line) {
    final ids = _screenIds;
    for (final id in [entry.from, entry.to]) {
      if (!ids.contains(id)) {
        return _reject(entry, 'the map has no screen "$id"');
      }
    }
    final path = entry.evidence.file;
    final edge = (entry.from, entry.to, path, line);
    final known = _draft
        .read('edges')
        .any(
          (item) =>
              _isAt(item, path, line) &&
              (item! as Map)['a'] == entry.from &&
              (item as Map)['b'] == entry.to,
        );
    if (_addedEdges.contains(edge) ||
        (known && entry.action == OverrideAction.add)) {
      return _warn(entry, 'this link is already in the map', line);
    }
    if (entry.action == OverrideAction.resolve && !_answer(path, line)) {
      return _reject(
        entry,
        'the map has no unresolved navigation at $path:$line; '
        'scan again if the code changed',
      );
    }
    _addedEdges.add(edge);
    applied++;
    if (known) return;
    _draft.list('edges').add({
      'a': entry.from,
      'b': entry.to,
      'f': path,
      'l': line,
      'src': _source(entry, line),
    });
  }

  /// Takes one unresolved navigation off [path]:[line]. A line that was
  /// answered before may have a second destination.
  bool _answer(String path, int line) {
    final index = _draft
        .read('unres')
        .indexWhere((item) => _isAt(item, path, line));
    if (index < 0) return _answeredLines.contains('$path:$line');
    _draft.list('unres').removeAt(index);
    _answeredLines.add('$path:$line');
    resolvedEdges++;
    return true;
  }

  void _resolveRequest(ApiOverride entry, int line) {
    final path = entry.evidence.file;
    final request = '$path:$line ${entry.method} ${entry.path}';
    if (_answeredRequests.contains(request)) {
      return _warn(entry, 'this request is already resolved', line);
    }
    if (!_spellsPath(entry.path)) {
      return _reject(entry, '"${entry.path}" names no path');
    }
    final items = _draft.read('api');
    final open = [
      for (var i = 0; i < items.length; i++)
        if (_isAt(items[i], path, line) &&
            !_spellsPath((items[i]! as Map)['u']) &&
            ((items[i]! as Map)['v'] ?? entry.method) == entry.method)
          i,
    ];
    if (open.isEmpty) {
      return _reject(
        entry,
        'the map has no unresolved ${entry.method} request at $path:$line',
      );
    }
    final missing = _unknownModel(entry);
    if (missing != null) return _reject(entry, missing);
    final item = _draft.change('api', open.first)
      ..['v'] = entry.method
      ..['u'] = entry.path
      ..['src'] = _source(entry, line);
    _describe(item, entry, line);
    _answeredRequests.add(request);
    resolvedApi++;
    applied++;
  }

  /// Whether [url] says more than a host and placeholders, as coverage counts.
  bool _spellsPath(Object? url) =>
      url is String &&
      urlPath(url).replaceAll(_placeholder, '').contains(_letterOrDigit);

  static final RegExp _placeholder = RegExp(r'\{[^}]*\}');
  static final RegExp _letterOrDigit = RegExp('[A-Za-z0-9]');

  void _describeRequest(ApiOverride entry, int line) {
    final items = _draft.read('api');
    final matches = [
      for (var i = 0; i < items.length; i++)
        if (_matches(items[i]! as Map<String, Object?>, entry)) i,
    ];
    if (matches.isEmpty) {
      return _reject(
        entry,
        'the map has no request ${entry.method} ${entry.path}',
      );
    }
    final missing = _unknownModel(entry);
    if (missing != null) return _reject(entry, missing);
    var changed = false;
    for (final index in matches) {
      final item = _draft.change('api', index);
      if (_describe(item, entry, line)) changed = true;
    }
    if (changed) applied++;
  }

  bool _matches(Map<String, Object?> item, ApiOverride entry) {
    final url = item['u'];
    return item['v'] == entry.method &&
        url is String &&
        (url == entry.path || urlPath(url) == entry.path);
  }

  bool _describe(Map<String, Object?> item, ApiOverride entry, int line) =>
      _set(item, entry, line, {
        'description': entry.description,
        'req': entry.requestModel,
        'res': entry.responseModel,
      });

  /// Writes the non-null [values] into [item], the first entry winning.
  bool _set(
    Map<String, Object?> item,
    OverrideEntry entry,
    int line,
    Map<String, String?> values,
  ) {
    var changed = false;
    for (final MapEntry(:key, :value) in values.entries) {
      if (value == null) continue;
      if (_setFields.contains((item, key))) {
        if (item[key] != value) {
          _warn(entry, 'an earlier entry already set "$key"', line);
        }
        continue;
      }
      item[key] = value;
      _setFields.add((item, key));
      changed = true;
    }
    if (changed) item.putIfAbsent('src', () => _source(entry, line));
    return changed;
  }

  /// Every model and class name of the project.
  late final Set<Object?> _models = {
    for (final model in atlas.map['models'] as List<Object?>? ?? const [])
      (model! as Map)['n'],
    for (final type in atlas.code['cls'] as List<Object?>? ?? const [])
      (type! as Map)['n'],
  };

  /// Why a model of [entry] is unknown, or null. `List<Order>` names `Order`.
  String? _unknownModel(ApiOverride entry) {
    for (final model in [entry.requestModel, entry.responseModel]) {
      if (model == null) continue;
      final name = RegExp(r'^List<(.+)>$').firstMatch(model)?[1] ?? model;
      if (!_models.contains(name)) return 'the map has no model "$name"';
    }
    return null;
  }

  void _screen(ScreenOverride entry, int line) {
    final index = _draft
        .read('screens')
        .indexWhere((item) => (item! as Map)['id'] == entry.id);
    if (index < 0) return _reject(entry, 'the map has no screen "${entry.id}"');
    final area = entry.area;
    if (area != null && _areas.isNotEmpty && !_areas.contains(area)) {
      return _reject(entry, 'the project has no area "$area"');
    }
    final item = _draft.change('screens', index);
    if (_set(item, entry, line, {
      'description': entry.description,
      'area': area,
    })) {
      applied++;
    }
  }

  late final Set<Object?> _areas = {
    for (final file in atlas.code['files'] as List<Object?>? ?? const [])
      (file! as Map)['a'],
  }..remove(null);
}
