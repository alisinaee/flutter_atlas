/// Extracts JSON-deserializable, `@freezed`, `@JsonSerializable`, `toJson()`,
/// and API-referenced data model classes with their fields.
library;

import 'ir_types.dart';
import 'json_names.dart';
import 'symbol_index.dart';

/// A detected data model class with up to 40 `(fieldName, fieldType)` pairs.
class DataModel {
  const DataModel({
    required this.name,
    required this.superclass,
    required this.file,
    required this.line,
    required this.fields,
    this.jsonNames = const [],
  });

  final String name;
  final String? superclass;
  final String file;
  final int line;
  final List<(String, String)> fields;

  /// The fields that JSON calls something else.
  final List<JsonName> jsonNames;

  /// A copy with the JSON names that [naming] finds.
  DataModel withJsonNames(JsonNaming naming) => DataModel(
    name: name,
    superclass: superclass,
    file: file,
    line: line,
    fields: fields,
    jsonNames: naming.namesOf(name, file, [for (final f in fields) f.$1]),
  );
}

const Set<String> _modelAnnotations = {
  'freezed',
  'Freezed',
  'JsonSerializable',
};

const Set<String> _modelFactoryMethods = {
  'new.fromJson',
  'new.fromServerJson',
  'new.fromMap',
  'new.fromPick',
  'fromJson',
  'fromServerJson',
  'fromMap',
  'fromPick',
  'toJson',
  'toMap',
};

final RegExp _nonModelSuffix = RegExp(
  r'(Widget|State|Screen|View|Page|Dialog|Sheet|Bloc|Cubit|Notifier|'
  r'Controller|Repository|Service|DataSource|Provider|Client|Router)$',
);

final RegExp _typeToken = RegExp(r'\b([A-Z][A-Za-z0-9_]*)\b');

/// Scans classes in [index] for data models:
/// - `fromJson` / `fromServerJson` / `fromMap` / `fromPick` (including Dart 3.10 shorthand)
/// - `toJson` / `toMap` DTOs
/// - `@freezed` / `@Freezed` / `@JsonSerializable` classes
/// - classes referenced directly by API requests/responses ([apiReferencedTypes])
///   plus their nested model field types.
List<DataModel> extractDataModels({
  required SymbolIndex index,
  required Map<String, String> sourceByFile,
  Set<String> apiReferencedTypes = const {},
}) {
  final byName = <String, DataModel>{};

  void addClass(IrClass cls) {
    if (byName.containsKey(cls.name)) return;
    final fieldsMap = cls.fields.isNotEmpty
        ? cls.fields
        : (index.classes[SymbolIndex.baseType(cls.superclass)]?.fields ??
              const <String, String>{});
    final fieldPairs = [
      for (final entry in fieldsMap.entries) (entry.key, entry.value),
    ];
    byName[cls.name] = DataModel(
      name: cls.name,
      superclass: cls.superclass,
      file: cls.file,
      line: cls.line,
      fields: takeList(fieldPairs, 40),
    );
  }

  // Pass 1: explicit serialization / annotation / API-referenced models.
  for (final cls in index.classes.values) {
    if (cls.isEnum || cls.name.startsWith('_')) continue;
    final fileSrc = sourceByFile[cls.file] ?? '';
    final hasExplicitFactory =
        cls.methods.any((m) => _modelFactoryMethods.contains(m.name)) ||
        RegExp(
          'factory\\s+${RegExp.escape(cls.name)}\\.from(Json|ServerJson|Map|Pick)',
        ).hasMatch(fileSrc);
    final hasModelAnnotation = cls.annotations.any(
      (a) => _modelAnnotations.contains(a),
    );
    final isApiRef =
        apiReferencedTypes.contains(cls.name) && cls.fields.isNotEmpty;

    if (!hasExplicitFactory && !hasModelAnnotation && !isApiRef) continue;
    final superBase = SymbolIndex.baseType(cls.superclass);
    final isStateHolderSuper =
        superBase.isNotEmpty && _nonModelSuffix.hasMatch(superBase);
    if (isStateHolderSuper && cls.fields.isEmpty) continue;
    if (!hasExplicitFactory &&
        !hasModelAnnotation &&
        _nonModelSuffix.hasMatch(cls.name)) {
      continue;
    }
    if (hasModelAnnotation &&
        cls.fields.isEmpty &&
        !hasExplicitFactory &&
        !isApiRef) {
      continue;
    }
    addClass(cls);
  }

  // Pass 2: include nested project model types referenced by Pass 1 fields (1 hop).
  final nested = <String>{};
  for (final model in byName.values) {
    for (final field in model.fields) {
      for (final m in _typeToken.allMatches(field.$2)) {
        final name = m.group(1)!;
        if (!byName.containsKey(name) && index.classes.containsKey(name)) {
          nested.add(name);
        }
      }
    }
  }
  for (final name in nested) {
    final cls = index.classes[name];
    if (cls == null || cls.isEnum || cls.name.startsWith('_')) continue;
    if (_nonModelSuffix.hasMatch(cls.name) || cls.fields.isEmpty) continue;
    addClass(cls);
  }

  return byName.values.toList();
}
