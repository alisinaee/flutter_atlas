/// Extracts JSON-deserializable data model classes (`factory X.fromJson` /
/// `fromServerJson`) and their fields.
library;

import 'ir_types.dart';
import 'symbol_index.dart';

/// A detected data model class with up to 14 `(fieldName, fieldType)` pairs.
class DataModel {
  const DataModel({
    required this.name,
    required this.superclass,
    required this.file,
    required this.line,
    required this.fields,
  });

  final String name;
  final String? superclass;
  final String file;
  final int line;
  final List<(String, String)> fields;
}

/// Scans classes in [index] for `factory <Class>.fromJson` / `fromServerJson`.
List<DataModel> extractDataModels({
  required SymbolIndex index,
  required Map<String, String> sourceByFile,
}) {
  final models = <DataModel>[];

  for (final cls in index.classes.values) {
    final fileSrc = sourceByFile[cls.file] ?? '';
    if (!fileSrc.contains('fromJson')) continue;

    final factoryPattern = RegExp(
      'factory ${RegExp.escape(cls.name)}\\.from(Json|ServerJson)',
    );
    if (!factoryPattern.hasMatch(fileSrc)) continue;

    final fieldsMap = cls.fields.isNotEmpty
        ? cls.fields
        : (index.classes[SymbolIndex.baseType(cls.superclass)]?.fields ??
            const <String, String>{});

    final fieldPairs = [
      for (final entry in fieldsMap.entries) (entry.key, entry.value),
    ];

    models.add(DataModel(
      name: cls.name,
      superclass: cls.superclass,
      file: cls.file,
      line: cls.line,
      fields: takeList(fieldPairs, 14),
    ));
  }

  return models;
}
