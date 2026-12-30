/// The requests of a map as an OpenAPI 3.1 document.
///
/// It describes what the app sends, read from its source. Nothing is filled in
/// that the source does not say: unknown types are empty schemas and unknown
/// addresses are listed under `x-unresolved`.
library;

import 'dart:convert';

import '../atlas.dart';
import '../map/backend_calls.dart';
import '../mcp/safety.dart';
import 'openapi_schemas.dart';
import 'openapi_url.dart';

const String _description =
    'These are the HTTP calls the app makes, found by reading its source '
    'without running it. This is not the contract of the API: servers, '
    'parameters, bodies and responses are only what the app shows. Property '
    'names are Dart field names and may differ from the JSON keys. x-evidence '
    'gives the source file and line.';

const Set<String> _httpMethods = {
  'get', 'put', 'post', 'delete', 'options', 'head', 'patch', 'trace', //
};
const Set<String> _bodyMethods = {'post', 'put', 'patch', 'delete'};
const Set<String> _otherProtocols = {
  'WS', 'CALL', 'QUERY', 'MUTATION', 'SUBSCRIPTION', //
};

/// Header parameters OpenAPI ignores.
const Set<String> _ignoredHeaders = {'accept', 'content-type', 'authorization'};

/// One request of the map with its parsed address.
class _Call {
  _Call(this.facts)
    : url = parseAppUrl(redactSecrets('${facts['u'] ?? ''}')),
      verb = '${facts['v']}';

  final Map<Object?, Object?> facts;
  final AppUrl url;
  final String verb;

  /// Whether the call is something other than an HTTP request.
  bool get isOtherProtocol =>
      _otherProtocols.contains(verb) ||
      backendSchemes.any('${facts['u']}'.startsWith);

  String? text(String key) => facts[key] as String?;

  Map<String, Object?> get evidence => {
    'file': facts['f'],
    'line': facts['l'],
    if ('${facts['c'] ?? ''}'.isNotEmpty) 'class': facts['c'],
    if ('${facts['m'] ?? ''}'.isNotEmpty) 'method': '${facts['m']}'.trim(),
  };

  List<String> keys(String key) => switch (facts[key]) {
    final Map<Object?, Object?> map => [for (final k in map.keys) '$k'],
    final List<Object?> list => [for (final k in list) '$k'],
    _ => const [],
  };
}

/// Calls that share a path template, by method.
class _Path {
  _Path(_Call first)
    : template = first.url,
      names = [for (final p in first.url.parameters) p.name];

  final AppUrl template;
  final List<String> names;
  final Map<String, List<_Call>> operations = {};
}

/// Builds the OpenAPI 3.1 document of [atlas].
Map<String, Object?> openApiDocument(Atlas atlas) {
  final schemas = ModelSchemas(_maps(atlas.map['models']));
  final calls = [for (final facts in _maps(atlas.map['api'])) _Call(facts)]
    ..sort(_bySource);
  final paths = <String, _Path>{};
  final unresolved = <_Call>[];
  final other = <_Call>[];
  for (final call in calls) {
    final method = call.verb.toLowerCase();
    if (call.isOtherProtocol) {
      other.add(call);
    } else if (!_httpMethods.contains(method) || call.url.problem != null) {
      unresolved.add(call);
    } else {
      final path = paths.putIfAbsent(call.url.shape, () => _Path(call));
      path.operations.putIfAbsent(method, () => []).add(call);
    }
  }

  final ids = <String>{};
  final sorted = paths.values.toList()
    ..sort(
      (a, b) =>
          a.template.template(a.names).compareTo(b.template.template(b.names)),
    );
  final commit = atlas.meta.commit;
  return {
    'openapi': '3.1.0',
    'info': {
      'title': '${redactSecrets(atlas.meta.name)}: calls the app makes',
      'version': commit ?? 'unknown',
      'description': _description,
    },
    'paths': {
      for (final path in sorted)
        path.template.template(path.names): _pathItem(path, schemas, ids),
    },
    'components': {'schemas': schemas.components},
    if (unresolved.isNotEmpty)
      'x-unresolved': [for (final call in unresolved) _listed(call, true)],
    if (other.isNotEmpty)
      'x-non-http': [for (final call in other) _listed(call, false)],
  };
}

List<Map<Object?, Object?>> _maps(Object? value) => [
  if (value is List) ...value.whereType<Map<Object?, Object?>>(),
];

int _bySource(_Call a, _Call b) {
  var order = '${a.facts['f']}'.compareTo('${b.facts['f']}');
  if (order != 0) return order;
  order = (a.facts['l'] as int? ?? 0).compareTo(b.facts['l'] as int? ?? 0);
  if (order != 0) return order;
  return '${a.verb} ${a.facts['u']}'.compareTo('${b.verb} ${b.facts['u']}');
}

/// A call that is not an operation of the document.
Map<String, Object?> _listed(_Call call, bool unresolved) => {
  'method': call.verb,
  'address': call.url.shown,
  if (unresolved) 'reason': call.url.problem ?? 'The HTTP method is not known.',
  'x-evidence': [call.evidence],
};

Map<String, Object?> _pathItem(
  _Path path,
  ModelSchemas schemas,
  Set<String> ids,
) {
  final calls = path.operations.values.expand((list) => list).toList();
  return {
    if (path.names.isNotEmpty)
      'parameters': [
        for (var i = 0; i < path.names.length; i++)
          {
            'name': path.names[i],
            'in': 'path',
            'required': true,
            'schema': <String, Object?>{},
            'x-source-expressions': {
              for (final call in calls) call.url.parameters[i].expression,
            }.toList(),
          },
      ],
    for (final MapEntry(key: method, value: list) in path.operations.entries)
      method: _operation(
        method,
        list,
        schemas,
        id: _operationId(method, path, ids),
      ),
  };
}

String _operationId(String method, _Path path, Set<String> used) {
  final words = path.template
      .template(path.names)
      .split(RegExp('[^A-Za-z0-9]+'))
      .where((word) => word.isNotEmpty);
  final base = [method, ...words].join('_');
  var id = base;
  for (var n = 2; !used.add(id); n++) {
    id = '${base}_$n';
  }
  return id;
}

Map<String, Object?> _operation(
  String method,
  List<_Call> calls,
  ModelSchemas schemas, {
  required String id,
}) {
  Set<String> all(Iterable<String> Function(_Call) of) => {
    for (final call in calls) ...of(call),
  };
  final servers = all((c) => [?c.url.server]);
  final runtimeServers = all((c) => [?c.url.serverExpression]);
  final headers = all((c) => c.keys('hdr').map(redactSecrets));
  // Only a name with a dash is surely a header name and not a Dart constant.
  final named = headers.where(
    (name) =>
        name.contains('-') &&
        RegExp(r'^[A-Za-z0-9\-_]+$').hasMatch(name) &&
        !_ignoredHeaders.contains(name.toLowerCase()),
  );
  final otherHeaders = headers.difference(named.toSet());
  final query = all(
    (c) => [...c.url.queryNames, ...c.keys('qp').map(redactSecrets)],
  )..removeWhere((name) => name.contains('{') || name.isEmpty);
  final parameters = [
    for (final name in query)
      {'name': name, 'in': 'query', 'schema': <String, Object?>{}},
    for (final name in named)
      {'name': name, 'in': 'header', 'schema': <String, Object?>{}},
  ];
  final body = _bodyMethods.contains(method)
      ? _requestBody(calls, schemas)
      : null;
  final checks = all((c) => c.keys('st').map(redactSecrets));
  return {
    'operationId': id,
    if (servers.isNotEmpty)
      'servers': [
        for (final server in servers) {'url': server},
      ],
    if (parameters.isNotEmpty) 'parameters': parameters,
    'requestBody': ?body,
    'responses': _responses(calls, schemas, checks),
    if (runtimeServers.isNotEmpty)
      'x-server-expressions': runtimeServers.toList(),
    if (otherHeaders.isNotEmpty) 'x-header-expressions': otherHeaders.toList(),
    if (calls.any((c) => c.url.hasUnreadableQuery)) 'x-unreadable-query': true,
    if (calls.any((c) => c.facts['auth'] == true)) 'x-sends-auth-header': true,
    if (checks.isNotEmpty) 'x-status-checks': checks.toList(),
    'x-evidence': [for (final call in calls) call.evidence],
  };
}

/// One schema for several: `anyOf` when they differ.
Map<String, Object?> _combine(Iterable<Map<String, Object?>> schemas) {
  final distinct = {
    for (final schema in schemas)
      if (schema.isNotEmpty) jsonEncode(schema): schema,
  };
  if (distinct.isEmpty) return {};
  if (distinct.length == 1) return distinct.values.single;
  return {'anyOf': distinct.values.toList()};
}

/// The body the calls send, or null when none shows one.
Map<String, Object?>? _requestBody(List<_Call> calls, ModelSchemas schemas) {
  final sending = [
    for (final call in calls)
      if (call.text('req') != null ||
          call.keys('bk').isNotEmpty ||
          (call.text('b') ?? '').isNotEmpty)
        call,
  ];
  if (sending.isEmpty) return null;
  return {
    'content': {
      // The content type is not part of the map.
      '*/*': {
        'schema': _combine([
          for (final call in sending) _bodySchema(call, schemas),
        ]),
      },
    },
  };
}

Map<String, Object?> _bodySchema(_Call call, ModelSchemas schemas) {
  final type = call.text('req');
  final declared = type == null ? <String, Object?>{} : schemas.schema(type);
  if (declared.containsKey(r'$ref') || declared.containsKey('anyOf')) {
    return declared;
  }
  if (declared['type'] == 'array') return declared;
  final keys = call.keys('bk');
  if (keys.isEmpty) return declared;
  return {
    'type': 'object',
    'properties': {
      for (final key in keys) redactSecrets(key): <String, Object?>{},
    },
  };
}

final RegExp _statusCode = RegExp(r'[=!]=\s*([1-5]\d\d)\b');

/// `default`, unless the source checks for specific status codes. The data
/// read from the response goes on the first success code.
Map<String, Object?> _responses(
  List<_Call> calls,
  ModelSchemas schemas,
  Set<String> checks,
) {
  final codes = {
    for (final check in checks)
      for (final match in _statusCode.allMatches(check)) match[1]!,
  }.toList()..sort();
  final schema = _combine([
    for (final call in calls)
      schemas.response(call.text('res'), call.text('ret')),
  ]);
  final success = codes.where((code) => code.startsWith('2')).firstOrNull;
  Map<String, Object?> response(String description, {bool data = false}) => {
    'description': description,
    if (data && schema.isNotEmpty)
      'content': {
        '*/*': {'schema': schema},
      },
  };
  return {
    for (final code in codes)
      code: response(
        'The app checks for this status code.',
        data: code == success,
      ),
    if (success == null)
      'default': response('What the app reads from the response.', data: true),
  };
}
