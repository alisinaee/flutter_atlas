/// Typed access to the objects of a hand-written JSON file.
library;

/// A field that is missing or has the wrong shape.
class FieldError implements Exception {
  const FieldError(this.field, this.message);

  /// Json path such as `edges[2].from`.
  final String field;
  final String message;

  @override
  String toString() => '$field: $message';
}

/// One JSON object and its place in the file. Every read throws [FieldError]
/// when the value has the wrong shape.
class JsonFields {
  JsonFields._(this.json, this.path);

  /// Reads [value], which must be an object.
  factory JsonFields.of(Object? value, String path) {
    if (value is Map<String, Object?>) return JsonFields._(value, path);
    throw FieldError(path, 'must be an object');
  }

  final Map<String, Object?> json;
  final String path;

  /// The json path of [key].
  String at(String key) => path.isEmpty ? key : '$path.$key';

  bool has(String key) => json[key] != null;

  /// A non-blank text that must be present.
  String string(String key) =>
      optionalString(key) ?? (throw FieldError(at(key), 'is required'));

  /// A non-blank text, or null when the key is absent.
  String? optionalString(String key) {
    final value = json[key];
    if (value == null) return null;
    if (value is String && value.trim().isNotEmpty) return value;
    throw FieldError(at(key), 'must be a non-empty string');
  }

  int integer(String key) {
    final value = json[key];
    if (value is int) return value;
    throw FieldError(at(key), 'must be a whole number');
  }

  /// A list, empty when the key is absent.
  List<Object?> optionalList(String key) => has(key) ? list(key) : const [];

  List<Object?> list(String key) {
    final value = json[key];
    if (value is List<Object?>) return value;
    throw FieldError(at(key), 'must be a list');
  }

  /// The objects of the list at [key].
  List<JsonFields> objects(String key) {
    final values = list(key);
    return [
      for (var i = 0; i < values.length; i++)
        JsonFields.of(values[i], '${at(key)}[$i]'),
    ];
  }

  JsonFields object(String key) => JsonFields.of(json[key], at(key));

  /// The keys of this object that are not in [known].
  List<String> unknownKeys(Set<String> known) => [
    for (final key in json.keys)
      if (!known.contains(key)) key,
  ];
}
