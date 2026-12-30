/// Data models of the map as OpenAPI schemas, and Dart type names as
/// references to them.
library;

import '../mcp/safety.dart';

const Map<String, String> _primitives = {
  'String': 'string',
  'int': 'integer',
  'double': 'number',
  'num': 'number',
  'bool': 'boolean',
};
const Set<String> _lists = {'List', 'Set', 'Iterable', 'IList', 'ISet'};
const Set<String> _maps = {'Map', 'IMap'};

/// Generic types that only carry a result to the caller.
const Set<String> _carriers = {
  'Future', 'FutureOr', 'Result', 'ServiceResult', 'ApiResponse', 'Response', //
  'Option',
};
const Set<String> _eithers = {'Either', 'ResultDart', 'TaskEither'};

/// A Dart type split into its name, type arguments and nullability.
class _Type {
  _Type(this.name, this.arguments, {required this.nullable});

  factory _Type.parse(String source) {
    var text = source.trim();
    final nullable = text.endsWith('?');
    if (nullable) text = text.substring(0, text.length - 1).trim();
    final open = text.indexOf('<');
    if (open < 0 || !text.endsWith('>')) {
      return _Type(text, const [], nullable: nullable);
    }
    return _Type(
      text.substring(0, open).trim(),
      _split(text.substring(open + 1, text.length - 1)),
      nullable: nullable,
    );
  }

  final String name;
  final List<String> arguments;
  final bool nullable;

  static List<String> _split(String text) {
    final parts = <String>[];
    var depth = 0;
    var start = 0;
    for (var i = 0; i < text.length; i++) {
      if ('<({['.contains(text[i])) depth++;
      if ('>)}]'.contains(text[i])) depth--;
      if (text[i] == ',' && depth == 0) {
        parts.add(text.substring(start, i));
        start = i + 1;
      }
    }
    return parts..add(text.substring(start));
  }
}

/// The `components.schemas` of a map's `models`.
class ModelSchemas {
  ModelSchemas(List<Map<Object?, Object?>> models) {
    final used = <String>{};
    for (final model in models) {
      final name = '${model['n']}';
      final base = name.replaceAll(RegExp(r'[^A-Za-z0-9._\-]'), '_');
      var key = base;
      for (var n = 2; !used.add(key); n++) {
        key = '${base}_$n';
      }
      _models[key] = model;
      _keysByName.putIfAbsent(name, () => []).add(key);
    }
  }

  final Map<String, Map<Object?, Object?>> _models = {};
  final Map<String, List<String>> _keysByName = {};

  /// Every model as a schema, with the place it is declared.
  Map<String, Object?> get components => {
    for (final MapEntry(key: key, value: model) in _models.entries)
      key: _schemaOf(model),
  };

  Map<String, Object?> _schemaOf(Map<Object?, Object?> model) {
    final fields = model['fl'];
    return {
      'type': 'object',
      if (fields is List && fields.isNotEmpty)
        'properties': {
          for (final field in fields.whereType<List<Object?>>())
            redactSecrets('${field[0]}'): schema('${field[1]}'),
        },
      'x-evidence': [
        {'file': model['f'], 'line': model['l']},
      ],
    };
  }

  /// The schema of a Dart type. A type that says nothing about the data gives
  /// an empty schema.
  Map<String, Object?> schema(String dartType) {
    final type = _Type.parse(redactSecrets(dartType));
    final result = _plain(type);
    if (!type.nullable || result.isEmpty) return result;
    if (result['type'] case final String name) {
      return {
        ...result,
        'type': [name, 'null'],
      };
    }
    if (result[r'$ref'] != null) {
      return {
        'anyOf': [
          result,
          {'type': 'null'},
        ],
      };
    }
    return result;
  }

  Map<String, Object?> _plain(_Type type) {
    final primitive = _primitives[type.name];
    if (primitive != null) return {'type': primitive};
    if (_lists.contains(type.name)) {
      return {
        'type': 'array',
        'items': type.arguments.length == 1
            ? schema(type.arguments.single)
            : <String, Object?>{},
      };
    }
    if (_maps.contains(type.name)) return {'type': 'object'};
    return _reference(type.name) ?? _unknown(type.name);
  }

  /// A reference, when exactly one model has this name.
  Map<String, Object?>? _reference(String name) {
    final keys = _keysByName[name];
    if (keys == null || keys.length != 1) return null;
    return {r'$ref': '#/components/schemas/${keys.single}'};
  }

  Map<String, Object?> _unknown(String name) =>
      const {'dynamic', 'Object', 'void', ''}.contains(name)
      ? {}
      : {'x-dart-type': name};

  /// The schema of what a method returns. [model] is the type the scan found
  /// in it; [returnType] says whether there is one of it or a list.
  Map<String, Object?> response(String? model, String? returnType) {
    if (model == null) return {};
    final found = returnType == null ? null : _find(returnType, model);
    return found ?? {'x-dart-type': redactSecrets(model)};
  }

  Map<String, Object?>? _find(String source, String model) {
    final type = _Type.parse(source);
    if (type.name == model) return schema(model);
    final arguments = type.arguments;
    if (_carriers.contains(type.name) && arguments.length == 1) {
      return _find(arguments.single, model);
    }
    if (_eithers.contains(type.name) && arguments.length == 2) {
      return _find(arguments.last, model);
    }
    if (_lists.contains(type.name) && arguments.length == 1) {
      final items = _find(arguments.single, model);
      return items == null ? null : {'type': 'array', 'items': items};
    }
    return null;
  }
}
