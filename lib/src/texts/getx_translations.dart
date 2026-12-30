/// GetX: classes that extend `Translations` and give their texts in `keys`.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../types/analysis.dart';
import '../types/literal_sources.dart';
import 'translation_tables.dart';

/// Whether some scanned class extends `Translations`, which is worth parsing
/// the project for.
bool mayHaveGetxTranslations(List<Map<String, Object?>> ir) => ir.any(
  (file) => ((file['classes'] as List<Object?>?) ?? const []).any(
    (c) => c is Map && '${c['x']}'.split('<').first == 'Translations',
  ),
);

/// Where the tables of the GetX classes were written.
typedef TableLines = Set<({String file, int line})>;

/// Adds the texts of every `Translations` class declared in [files], in a file
/// that imports GetX. Returns the lines that hold them.
TableLines readGetxTranslations(
  Analysis analysis,
  Set<String> files,
  TranslationTables tables,
) {
  final reader = _Reader(analysis, tables);
  for (final cls in analysis.project.allClasses) {
    if (cls.superclass?.name != 'Translations' ||
        !files.contains(cls.unit.path) ||
        !cls.unit.importsPackage('get')) {
      continue;
    }
    final getter = cls.methods['keys'];
    final values = getter != null
        ? returnedExpressions(getter.body)
        : [?cls.fields['keys']?.initializer];
    if (values.isEmpty) reader.unread(cls.node, 'translation keys');
    for (final value in values) {
      reader.entries(value, reader.language);
    }
  }
  return reader.lines;
}

class _Reader {
  _Reader(this.analysis, this.tables);

  final Analysis analysis;
  final TranslationTables tables;
  final TableLines lines = {};

  void unread(AstNode at, String what) => tables.problems.add(
    TextProblem(
      analysis.project.unitOf(at).path,
      analysis.project.lineOf(at),
      '$what cannot be read',
    ),
  );

  /// Gives [visit] each entry of the map [e] stands for, spreads included.
  void entries(Expression e, void Function(MapLiteralEntry) visit) {
    final found = followValues(analysis, e, (value) {
      if (value is! SetOrMapLiteral) return unread(value, 'translation table');
      for (final element in value.elements) {
        _element(element, visit);
      }
    });
    if (!found) unread(e, 'translation table');
  }

  void _element(
    CollectionElement element,
    void Function(MapLiteralEntry) visit,
  ) {
    switch (element) {
      case MapLiteralEntry():
        visit(element);
      case SpreadElement():
        entries(element.expression, visit);
      case IfElement():
        _element(element.thenElement, visit);
        final other = element.elseElement;
        if (other != null) _element(other, visit);
      default:
        unread(element, 'translation entry');
    }
  }

  /// `'en_US': {...}`.
  void language(MapLiteralEntry entry) {
    final code = analysis.evaluator.text(entry.key);
    if (code.isUnknown) return unread(entry, 'translation language');
    final table = tables.language(code.text);
    entries(entry.value, (text) {
      final key = analysis.evaluator.text(text.key);
      final value = analysis.evaluator.text(text.value);
      if (key.isUnknown || value.isUnknown) {
        return unread(text, 'translation entry');
      }
      table[key.text] = value.text;
      lines.add((
        file: analysis.project.unitOf(text).path,
        line: analysis.project.lineOf(text),
      ));
    });
  }
}
