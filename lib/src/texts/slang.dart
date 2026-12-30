/// Slang: `*.i18n.json` and `*.i18n.yaml` files, configured by `slang.yaml` or
/// `build.yaml`.
library;

import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'bounded_files.dart';
import 'translation_parsers.dart';
import 'translation_tables.dart';

/// The settings of a Slang project that change which texts exist.
class SlangConfig {
  /// Creates settings; the defaults are Slang's.
  const SlangConfig({
    this.baseLocale = 'en',
    this.inputDirectory,
    this.patterns = const ['.i18n.json', '.i18n.yaml'],
    this.namespaces = false,
    this.translateVar = 't',
    this.outputFile = 'strings.g.dart',
    this.camelKeys = false,
  });

  /// Reads `slang.yaml`, else the `slang_build_runner` options of `build.yaml`.
  factory SlangConfig.load(String root) {
    final options =
        _yaml(root, 'slang.yaml') ?? _buildOptions(_yaml(root, 'build.yaml'));
    if (options == null) return const SlangConfig();
    String? text(String key) {
      final value = options[key];
      return value is String && value.isNotEmpty ? value : null;
    }

    const defaults = SlangConfig();
    final pattern = text('input_file_pattern');
    return SlangConfig(
      baseLocale: text('base_locale') ?? defaults.baseLocale,
      inputDirectory: text('input_directory'),
      patterns: pattern == null ? defaults.patterns : [pattern],
      namespaces: options['namespaces'] == true,
      translateVar: text('translate_var') ?? defaults.translateVar,
      outputFile: text('output_file_name') ?? defaults.outputFile,
      camelKeys: text('key_case') == 'camel',
    );
  }

  final String baseLocale;
  final String? inputDirectory;

  /// File name endings of translation files.
  final List<String> patterns;
  final bool namespaces;

  /// The global accessor, `t` unless renamed.
  final String translateVar;

  /// File name of the generated code.
  final String outputFile;
  final bool camelKeys;
}

Map<Object?, Object?>? _yaml(String root, String path) {
  final text = readProjectFile(root, path);
  if (text == null) return null;
  try {
    final decoded = loadYaml(text);
    return decoded is Map ? decoded : null;
  } on YamlException {
    return null;
  }
}

Map<Object?, Object?>? _buildOptions(Map<Object?, Object?>? build) {
  final targets = build?['targets'];
  if (targets is! Map) return null;
  for (final target in targets.values) {
    final builders = target is Map ? target['builders'] : null;
    if (builders is! Map) continue;
    for (final entry in builders.entries) {
      final options = entry.value is Map
          ? (entry.value as Map)['options']
          : null;
      if ('${entry.key}'.contains('slang') && options is Map) return options;
    }
  }
  return null;
}

final RegExp _locale = RegExp(
  r'^(?:[a-z]{2}|fil|ckb|kab|haw|yue|ast)'
  r'(?:[_-][A-Z][a-z]{3})?(?:[_-](?:[A-Z]{2}|\d{3}))?$',
);
final RegExp _localeSuffix = RegExp(
  r'^(.*?)[_-]((?:[a-z]{2}|fil|ckb|kab|haw|yue|ast)'
  r'(?:[_-][A-Z][a-z]{3})?(?:[_-](?:[A-Z]{2}|\d{3}))?)$',
);
final RegExp _wordBreak = RegExp(r'[_\- ]+(\w)');

String _camel(String name) =>
    name.replaceAllMapped(_wordBreak, (match) => match[1]!.toUpperCase());

/// The language and namespace a translation file holds, from its name and, for
/// namespaces, the folder above it.
({String locale, String? namespace}) slangFileName(
  String path,
  String pattern,
  SlangConfig config,
) {
  final name = p.posix.basename(path);
  final stem = name.substring(0, name.length - pattern.length);
  final suffixed = _localeSuffix.firstMatch(stem);
  if (!config.namespaces) {
    final locale = _locale.hasMatch(stem) ? stem : suffixed?[2];
    return (locale: locale ?? config.baseLocale, namespace: null);
  }
  if (suffixed != null) {
    return (locale: suffixed[2]!, namespace: suffixed[1]);
  }
  final folder = p.posix.basename(p.posix.dirname(path));
  return (
    locale: _locale.hasMatch(folder) ? folder : config.baseLocale,
    namespace: stem,
  );
}

/// Adds the Slang translation files of the project to [tables].
void readSlang(String root, SlangConfig config, TranslationTables tables) {
  tables.baseLanguage ??= config.baseLocale;
  final folder = config.inputDirectory;
  final paths = [
    for (final search in folder == null ? const ['lib', 'assets'] : [folder])
      ...listProjectFiles(root, search, recursive: true),
  ];
  for (final path in paths) {
    final pattern = config.patterns
        .where((ending) => path.endsWith(ending))
        .firstOrNull;
    if (pattern == null) continue;
    final text = readProjectFile(root, path);
    if (text == null) {
      tables.problems.add(
        TextProblem(path, 1, 'translation file cannot be read'),
      );
      continue;
    }
    final decoded = decodeTranslationFile(path, text, tables);
    if (decoded == null) continue;
    final file = slangFileName(path, pattern, config);
    final flat = <String, String>{};
    final namespace = file.namespace;
    flattenTranslations(
      decoded,
      flat,
      prefix: namespace == null ? '' : '${_camel(namespace)}.',
      foldPlurals: true,
    );
    final table = tables.language(file.locale);
    for (final entry in flat.entries) {
      final key = config.camelKeys
          ? entry.key.split('.').map(_camel).join('.')
          : entry.key;
      table[key] = entry.value;
    }
  }
}
