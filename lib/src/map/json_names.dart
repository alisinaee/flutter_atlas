/// The JSON names that `json_serializable` and `freezed` give the fields of a
/// data model: `@JsonKey`, `@JsonSerializable(fieldRename:)` and the
/// `field_rename` option in `build.yaml`.
library;

import 'dart:io';

import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import '../types/analysis.dart';

/// How `json_serializable` renames a Dart field.
enum FieldRename {
  none,
  kebab,
  snake,
  pascal,
  screamingSnake;

  /// The JSON name of the Dart field [name], exactly as the generator writes
  /// it: every capital starts a word, so `userID` becomes `user_i_d`.
  String apply(String name) => switch (this) {
    none => name,
    kebab => _separated(name, '-'),
    snake => _separated(name, '_'),
    screamingSnake => _separated(name, '_').toUpperCase(),
    pascal => name.isEmpty ? name : name[0].toUpperCase() + name.substring(1),
  };

  static String _separated(String name, String separator) =>
      name.replaceAllMapped(RegExp('[A-Z]'), (match) {
        final lower = match[0]!.toLowerCase();
        return match.start > 0 ? '$separator$lower' : lower;
      });

  /// The value written as [text], such as `FieldRename.snake`, `.snake` or
  /// `snake`; null for anything else.
  static FieldRename? parse(String? text) =>
      values.asNameMap()[text?.split('.').last];
}

/// A field whose name in JSON differs from its name in Dart.
class JsonName {
  const JsonName(this.field, this.name) : excluded = false;

  /// A field that is neither read from nor written to JSON.
  const JsonName.excluded(this.field) : name = null, excluded = true;

  /// The name in Dart.
  final String field;

  /// The name in JSON; null when [excluded], or when the code gives a name
  /// that cannot be read without running it.
  final String? name;
  final bool excluded;
}

const int _maxBuildFileBytes = 256 * 1024;

/// The project-wide `field_rename` of `json_serializable` in `build.yaml`.
///
/// A missing, unreadable, linked-outside or oversized file means no renaming.
FieldRename buildFieldRename(String projectRoot) {
  try {
    final file = File(p.join(projectRoot, 'build.yaml'));
    final real = file.resolveSymbolicLinksSync();
    final root = Directory(projectRoot).resolveSymbolicLinksSync();
    if (!p.isWithin(root, real) || file.lengthSync() > _maxBuildFileBytes) {
      return FieldRename.none;
    }
    return _renameOption(loadYaml(file.readAsStringSync()));
  } on FileSystemException {
    return FieldRename.none;
  } on YamlException {
    return FieldRename.none;
  }
}

/// `targets → $default → builders → json_serializable → options`.
FieldRename _renameOption(Object? document) {
  Object? child(Object? node, String key) => node is Map ? node[key] : null;
  final builders = child(
    child(child(document, 'targets'), r'$default'),
    'builders',
  );
  final builder =
      child(builders, 'json_serializable') ??
      child(builders, 'json_serializable|json_serializable');
  final value = child(child(builder, 'options'), 'field_rename');
  return FieldRename.parse(value is String ? value : null) ?? FieldRename.none;
}

/// Reads the JSON names of model fields from the type table.
class JsonNaming {
  JsonNaming(this.analysis, this.projectDefault);

  final Analysis analysis;

  /// What applies when a class does not set `fieldRename` itself.
  final FieldRename projectDefault;

  /// The fields among [fields] of the class [name] declared in [file] whose
  /// JSON name differs from the Dart name. Empty for a class whose JSON code
  /// is not generated, since its names are whatever that code says.
  List<JsonName> namesOf(String name, String file, Iterable<String> fields) {
    final cls = analysis.project.classes[name]
        ?.where((c) => c.unit.path == file)
        .firstOrNull;
    if (cls == null || !_isGenerated(cls)) return const [];
    final rename = _renameOf(cls);
    return [for (final field in fields) ?_nameOf(cls, field, rename)];
  }

  bool _isGenerated(ClassInfo cls) =>
      _serializableAnnotations(cls).isNotEmpty ||
      (cls.annotation('freezed') ?? cls.annotation('Freezed')) != null &&
          (cls.constructors.containsKey('fromJson') ||
              cls.methods.containsKey('fromJson'));

  /// `@JsonSerializable` on the class, or on a factory as `freezed` allows.
  Iterable<Annotation> _serializableAnnotations(ClassInfo cls) => [
    ?cls.annotation('JsonSerializable'),
    for (final constructor in cls.constructors.values)
      for (final annotation in constructor.metadata)
        if (annotation.name.name == 'JsonSerializable') annotation,
  ];

  FieldRename _renameOf(ClassInfo cls) {
    for (final annotation in _serializableAnnotations(cls)) {
      final value = _argument(annotation, 'fieldRename');
      final rename = FieldRename.parse(value?.toSource());
      if (rename != null) return rename;
    }
    return projectDefault;
  }

  JsonName? _nameOf(ClassInfo cls, String field, FieldRename rename) {
    final declared = analysis.project.field(cls.name, field);
    final parameter = _factoryParameter(cls, field);
    // Static fields are never part of the JSON.
    if (parameter == null && (declared?.isStatic ?? false)) return null;
    final key = _jsonKey(parameter?.metadata ?? _fieldMetadata(declared));
    if (key != null && _isExcluded(key)) return JsonName.excluded(field);
    final explicit = key == null ? null : _argument(key, 'name');
    final json = explicit == null ? rename.apply(field) : _constant(explicit);
    return json == field ? null : JsonName(field, json);
  }

  /// The parameter called [name] of a factory, where `freezed` fields live.
  FormalParameter? _factoryParameter(ClassInfo cls, String name) {
    for (final constructor in cls.constructors.values) {
      final node = constructor.node;
      if (node is! ConstructorDeclaration || node.factoryKeyword == null) {
        continue;
      }
      for (final parameter in node.parameters.parameters) {
        if (parameter.name?.lexeme == name) return parameter;
      }
    }
    return null;
  }

  List<Annotation> _fieldMetadata(VariableInfo? field) => switch (field?.node) {
    final FormalParameter parameter => parameter.metadata,
    final VariableDeclaration variable => switch (variable.parent?.parent) {
      final FieldDeclaration declaration => declaration.metadata,
      _ => const [],
    },
    _ => const [],
  };

  Annotation? _jsonKey(List<Annotation> metadata) =>
      metadata.where((a) => a.name.name == 'JsonKey').firstOrNull;

  bool _isExcluded(Annotation key) {
    bool isValue(String name, bool value) {
      final argument = _argument(key, name);
      return argument is BooleanLiteral && argument.value == value;
    }

    return isValue('ignore', true) ||
        isValue('includeFromJson', false) && isValue('includeToJson', false);
  }

  Expression? _argument(Annotation annotation, String name) {
    for (final argument in annotation.arguments?.arguments ?? const []) {
      if (argument is NamedArgument && argument.name.lexeme == name) {
        return argument.argumentExpression;
      }
    }
    return null;
  }

  /// The string [expression] stands for, or null when part of it is unknown.
  String? _constant(Expression expression) {
    final value = analysis.evaluator.text(expression);
    return value.isUnknown || value.text != value.literal ? null : value.text;
  }
}
