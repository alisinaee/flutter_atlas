/// Parses translation files into flat `a.b.c` keys.
library;

import 'dart:convert';

import 'package:yaml/yaml.dart';

import 'line_finder.dart';
import 'translation_tables.dart';

/// Nesting and entry limits; YAML aliases can otherwise expand without end.
const int _maxDepth = 16;
const int _maxEntries = 50000;

const Set<String> _pluralForms = {
  'zero', 'one', 'two', 'few', 'many', 'other', //
};

/// Decodes a JSON or YAML translation file, by the extension of [path]. A file
/// that cannot be parsed adds a problem and gives `null`.
Map<Object?, Object?>? decodeTranslationFile(
  String path,
  String text,
  TranslationTables tables,
) {
  void problem(int line) => tables.problems.add(
    TextProblem(path, line, 'translation file cannot be parsed'),
  );
  try {
    final decoded = path.endsWith('.json')
        ? jsonDecode(text)
        : loadYaml(text) as Object?;
    return decoded is Map ? decoded : null;
  } on YamlException catch (error) {
    problem((error.span?.start.line ?? 0) + 1);
  } on FormatException catch (error) {
    final offset = (error.offset ?? 0).clamp(0, text.length);
    problem(LineFinder(text).lineAt(offset));
  }
  return null;
}

/// Flattens nested maps into [out]. With [foldPlurals], a map of plural forms,
/// or one marked `(plural)` or `(context=..)`, is one text, as Slang reads it.
void flattenTranslations(
  Map<Object?, Object?> node,
  Map<String, String> out, {
  String prefix = '',
  bool foldPlurals = false,
  int depth = 0,
}) {
  if (depth > _maxDepth) return;
  for (final entry in node.entries) {
    if (out.length >= _maxEntries) return;
    var name = '${entry.key}';
    if (name.startsWith('@')) continue;
    var folded = false;
    if (foldPlurals) {
      final marker = name.indexOf('(');
      if (marker > 0) {
        final modifier = name.substring(marker);
        folded = modifier.contains('plural') || modifier.contains('context');
        name = name.substring(0, marker);
      }
    }
    final value = entry.value;
    if (value is String) {
      out['$prefix$name'] = value;
    } else if (value is Map) {
      folded =
          folded ||
          foldPlurals &&
              value.isNotEmpty &&
              value.keys.every((key) => _pluralForms.contains(key));
      final shown = value['other'] ?? value.values.firstOrNull;
      if (folded && shown is String) {
        out['$prefix$name'] = shown;
      } else {
        flattenTranslations(
          value,
          out,
          prefix: '$prefix$name.',
          foldPlurals: foldPlurals,
          depth: depth + 1,
        );
      }
    }
  }
}
