/// The typed content of `flutter_atlas/overrides.json`.
library;

import 'evidence_check.dart';
import 'json_fields.dart';
import 'project_problem.dart';

/// What an override does to the map.
enum OverrideAction {
  /// Adds a description, area or model to an existing item.
  enrich,

  /// Answers an item the scan left unresolved.
  resolve,

  /// Adds a link the scan never saw.
  add,
}

/// An override that states a fact, so it needs a reason and evidence.
sealed class OverrideEntry {
  const OverrideEntry({
    required this.field,
    required this.action,
    required this.evidence,
    required this.reason,
  });

  /// Where the entry is in the file, such as `edges[2]`.
  final String field;
  final OverrideAction action;
  final EvidenceRef evidence;
  final String reason;
}

/// Adds a description or area to a screen.
class ScreenOverride extends OverrideEntry {
  const ScreenOverride({
    required super.field,
    required super.action,
    required super.evidence,
    required super.reason,
    required this.id,
    this.description,
    this.area,
  });

  final String id;
  final String? description;
  final String? area;
}

/// Resolves or adds a navigation from one screen to another.
class EdgeOverride extends OverrideEntry {
  const EdgeOverride({
    required super.field,
    required super.action,
    required super.evidence,
    required super.reason,
    required this.from,
    required this.to,
  });

  final String from;
  final String to;
}

/// Resolves an unresolved request, or describes a known one.
class ApiOverride extends OverrideEntry {
  const ApiOverride({
    required super.field,
    required super.action,
    required super.evidence,
    required super.reason,
    required this.method,
    required this.path,
    this.description,
    this.requestModel,
    this.responseModel,
  });

  /// Upper-case verb.
  final String method;
  final String path;
  final String? description;
  final String? requestModel;
  final String? responseModel;
}

/// A finding that is wrong, and why.
class Suppression {
  const Suppression({
    required this.field,
    required this.id,
    required this.reason,
  });

  final String field;

  /// An identity as `check --json` prints it.
  final String id;
  final String reason;
}

/// Every well-formed override of a project.
class Overrides {
  const Overrides({
    this.screens = const [],
    this.edges = const [],
    this.api = const [],
    this.suppressions = const [],
    this.invalidCount = 0,
  });

  final List<ScreenOverride> screens;
  final List<EdgeOverride> edges;
  final List<ApiOverride> api;
  final List<Suppression> suppressions;

  /// Entries that were left out because they are malformed.
  final int invalidCount;
}

/// Reads the object of an overrides file. Malformed entries are left out and
/// described in [problems].
Overrides parseOverrides(
  Map<String, Object?> json, {
  required String file,
  required List<ProjectProblem> problems,
}) => _OverridesParser(json, file, problems).parse();

class _OverridesParser {
  _OverridesParser(this.json, this.file, this.problems);

  final Map<String, Object?> json;
  final String file;
  final List<ProjectProblem> problems;
  var _invalid = 0;

  Overrides parse() {
    const sections = {'schema', 'screens', 'edges', 'api', 'suppressions'};
    _warnUnknown(JsonFields.of(json, ''), sections);
    final screens = _section('screens', _screen);
    final edges = _section('edges', _edge);
    final api = _section('api', _api);
    final suppressions = _section('suppressions', _suppression);
    return Overrides(
      screens: screens,
      edges: edges,
      api: api,
      suppressions: suppressions,
      invalidCount: _invalid,
    );
  }

  List<T> _section<T>(String key, T Function(JsonFields) read) {
    final value = json[key];
    if (value == null) return const [];
    if (value is! List<Object?>) {
      _reject(FieldError(key, 'must be a list'));
      return const [];
    }
    final entries = <T>[];
    for (var i = 0; i < value.length; i++) {
      try {
        entries.add(read(JsonFields.of(value[i], '$key[$i]')));
      } on FieldError catch (error) {
        _reject(error);
      }
    }
    return entries;
  }

  void _reject(FieldError error) {
    _invalid++;
    problems.add(ProjectProblem.error(file, error.message, entry: error.field));
  }

  void _warnUnknown(JsonFields fields, Set<String> known) {
    for (final key in fields.unknownKeys(known)) {
      problems.add(
        ProjectProblem.warning(file, 'unknown key', entry: fields.at(key)),
      );
    }
  }

  ScreenOverride _screen(JsonFields fields) {
    const keys = {'id', 'description', 'area'};
    final action = _action(fields, keys, const [OverrideAction.enrich]);
    final entry = ScreenOverride(
      field: fields.path,
      action: action,
      evidence: _evidence(fields),
      reason: fields.string('reason'),
      id: fields.string('id'),
      description: fields.optionalString('description'),
      area: fields.optionalString('area'),
    );
    if (entry.description == null && entry.area == null) {
      throw FieldError(fields.path, 'needs a "description" or an "area"');
    }
    return entry;
  }

  EdgeOverride _edge(JsonFields fields) {
    final action = _action(
      fields,
      const {'from', 'to'},
      const [OverrideAction.resolve, OverrideAction.add],
    );
    return EdgeOverride(
      field: fields.path,
      action: action,
      evidence: _evidence(fields),
      reason: fields.string('reason'),
      from: fields.string('from'),
      to: fields.string('to'),
    );
  }

  ApiOverride _api(JsonFields fields) {
    const keys = {'match', 'description', 'requestModel', 'responseModel'};
    final action = _action(fields, keys, const [
      OverrideAction.enrich,
      OverrideAction.resolve,
    ]);
    final match = fields.object('match');
    _warnUnknown(match, const {'method', 'path'});
    final entry = ApiOverride(
      field: fields.path,
      action: action,
      evidence: _evidence(fields),
      reason: fields.string('reason'),
      method: match.string('method').toUpperCase(),
      path: match.string('path'),
      description: fields.optionalString('description'),
      requestModel: fields.optionalString('requestModel'),
      responseModel: fields.optionalString('responseModel'),
    );
    final adds = entry.description ?? entry.requestModel ?? entry.responseModel;
    if (action == OverrideAction.enrich && adds == null) {
      throw FieldError(
        fields.path,
        'needs a "description", "requestModel" or "responseModel"',
      );
    }
    return entry;
  }

  Suppression _suppression(JsonFields fields) {
    _warnUnknown(fields, const {'id', 'reason'});
    return Suppression(
      field: fields.path,
      id: fields.string('id'),
      reason: fields.string('reason'),
    );
  }

  /// The action of an entry that has [keys] besides the shared ones.
  OverrideAction _action(
    JsonFields fields,
    Set<String> keys,
    List<OverrideAction> allowed,
  ) {
    _warnUnknown(fields, {...keys, 'action', 'evidence', 'reason'});
    final name = fields.string('action');
    for (final action in allowed) {
      if (action.name == name) return action;
    }
    throw FieldError(
      fields.at('action'),
      'unknown action "$name"; use ${allowed.map((a) => a.name).join(' or ')}',
    );
  }

  EvidenceRef _evidence(JsonFields fields) {
    final evidence = fields.object('evidence');
    _warnUnknown(evidence, EvidenceRef.keys);
    return EvidenceRef.fromFields(evidence);
  }
}
