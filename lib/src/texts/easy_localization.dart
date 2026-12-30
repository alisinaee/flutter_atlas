/// easy_localization: JSON and YAML files named by locale, and CSV files the
/// code names.
library;

import 'package:path/path.dart' as p;

import 'bounded_files.dart';
import 'translation_csv.dart';
import 'translation_parsers.dart';
import 'translation_tables.dart';

const List<String> _defaultFolders = [
  'assets/translations', 'assets/i18n', 'assets/lang', 'assets/langs',
  'assets/locales', 'assets/l10n', 'resources/langs', //
];

final RegExp _localeName = RegExp(
  r'^[a-z]{2,3}(?:[_-][A-Z][a-z]{3})?(?:[_-][A-Z]{2})?$',
);

/// Adds the easy_localization files to [tables]. [ir] supplies the string
/// literals that name the translation folder or a CSV file.
void readEasyLocalization(
  String root,
  List<Map<String, Object?>> ir,
  TranslationTables tables,
) {
  final named = _namedPaths(ir);
  for (final path in named.where((path) => path.endsWith('.csv'))) {
    _read(root, path, tables, (text) {
      readCsvTranslations(path, text, tables);
    });
  }
  final folders = {
    ...named.where((path) => !path.endsWith('.csv')),
    ..._defaultFolders,
  };
  for (final folder in folders) {
    for (final path in listProjectFiles(root, folder)) {
      final extension = p.posix.extension(path);
      final locale = p.posix.basenameWithoutExtension(path);
      if (!const {'.json', '.yaml', '.yml'}.contains(extension) ||
          !_localeName.hasMatch(locale)) {
        continue;
      }
      _read(root, path, tables, (text) {
        final decoded = decodeTranslationFile(path, text, tables);
        if (decoded != null) {
          flattenTranslations(decoded, tables.language(locale));
        }
      });
    }
  }
}

/// The `path:` of `EasyLocalization(..)` and every literal naming a CSV file,
/// relative to the project.
Set<String> _namedPaths(List<Map<String, Object?>> ir) {
  final paths = <String>{};
  for (final file in ir) {
    for (final raw in (file['strs'] as List<Object?>?) ?? const []) {
      if (raw is! Map) continue;
      final value = '${raw['s'] ?? ''}';
      final isPath = raw['call'] == 'EasyLocalization' && raw['arg'] == 'path';
      if (!isPath && !value.endsWith('.csv')) continue;
      final path = p.posix.normalize(value);
      if (p.posix.isRelative(path) && !path.startsWith('..')) paths.add(path);
    }
  }
  return paths;
}

void _read(
  String root,
  String path,
  TranslationTables tables,
  void Function(String text) parse,
) {
  final text = readProjectFile(root, path);
  if (text != null) {
    parse(text);
  } else if (listProjectFiles(root, p.posix.dirname(path)).contains(path)) {
    tables.problems.add(
      TextProblem(path, 1, 'translation file cannot be read'),
    );
  }
}
