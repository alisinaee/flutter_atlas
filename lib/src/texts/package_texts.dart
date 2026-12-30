/// The translations of projects that use a translation package, and the places
/// that use them. A package counts only when `pubspec.yaml` depends on it.
library;

import '../scan/parsed_sources.dart';
import '../types/analysis.dart';
import 'easy_localization.dart';
import 'getx_translations.dart';
import 'line_finder.dart';
import 'pubspec_reader.dart';
import 'slang.dart';
import 'translation_tables.dart';

export 'getx_translations.dart' show TableLines;
export 'translation_tables.dart';

/// One place where a key is used.
typedef TextUse = ({String key, String file, int line});

const Set<String> _slangPackages = {'slang', 'slang_flutter', 'fast_i18n'};

/// The package translations of one project.
class PackageTexts {
  PackageTexts._(
    this.tables,
    this.tableLines,
    this._slang,
    this._easy,
    this._getx,
  );

  /// Reads the translation files of the packages the project depends on.
  /// [ir] supplies the scanned files and the literals that name translation
  /// files. GetX tables are Dart code; [analysis] is loaded when not given, from
  /// [parsed] sources of the project if there are any.
  factory PackageTexts.read(
    String root,
    List<Map<String, Object?>> ir, [
    Analysis? analysis,
    ParsedSources? parsed,
  ]) {
    final dependencies = dependencyNames(root);
    final tables = TranslationTables();
    SlangConfig? slang;
    if (dependencies.any(_slangPackages.contains)) {
      slang = SlangConfig.load(root);
      readSlang(root, slang, tables);
    }
    final easy = dependencies.contains('easy_localization');
    if (easy) readEasyLocalization(root, ir, tables);
    final getx = dependencies.contains('get');
    var tableLines = <({String file, int line})>{};
    if (getx && mayHaveGetxTranslations(ir)) {
      tableLines = readGetxTranslations(
        analysis ?? Analysis.load(root, sources: parsed),
        {for (final file in ir) '${file['f']}'},
        tables,
      );
    }
    tables.byLanguage.removeWhere((_, table) => table.isEmpty);
    return PackageTexts._(tables, tableLines, slang, easy, getx);
  }

  final TranslationTables tables;

  /// Dart lines that define texts rather than show them.
  final TableLines tableLines;
  final SlangConfig? _slang;
  final bool _easy;
  final bool _getx;

  /// The places in [sources], by file path, that use a key. Each key is listed
  /// once per line.
  List<TextUse> uses(
    Map<String, String> sources, [
    List<Map<String, Object?>> ir = const [],
  ]) {
    final keys = tables.keys;
    if (keys.isEmpty) return const [];
    final uses = <TextUse>{};
    final constants = _getx ? _stringConstants(ir) : const <String, String>{};
    for (final MapEntry(key: file, value: source) in sources.entries) {
      final lines = LineFinder(source);
      void add(String key, int offset) {
        if (!lines.isComment(offset)) {
          uses.add((key: key, file: file, line: lines.lineAt(offset)));
        }
      }

      final slang = _slang;
      if (slang != null) _slangUses(source, slang, keys, add);
      if (_easy) _easyUses(source, keys, add);
      if (_getx) _getxUses(source, keys, constants, add);
    }
    return uses.toList();
  }
}

typedef _AddUse = void Function(String key, int offset);

bool _imports(String source, String uri) =>
    RegExp('^\\s*import\\s+[\'"][^\'"]*$uri', multiLine: true).hasMatch(source);

/// `t.home.title`, `context.t.home.title` and `Translations.of(context).x`.
/// A bare `t` counts only in a file that imports the generated strings.
void _slangUses(
  String source,
  SlangConfig config,
  Set<String> keys,
  _AddUse add,
) {
  final global = RegExp.escape(config.translateVar);
  final imported =
      _imports(source, RegExp.escape(config.outputFile)) ||
      _imports(source, 'package:(?:slang|slang_flutter|fast_i18n)/');
  final roots = [
    'context\\s*\\.\\s*$global',
    if (imported) global,
    if (imported) r'Translations\s*\.\s*of\(\s*\w+\s*\)',
  ].join('|');
  final chain = RegExp(
    '(?<![\\w\$.])(?:$roots)((?:\\s*[?!]?\\.\\s*[A-Za-z_]\\w*)+)',
  );
  final member = RegExp(r'[A-Za-z_]\w*');
  for (final match in chain.allMatches(source)) {
    final names = [for (final m in member.allMatches(match[1]!)) m[0]!];
    // The longest leading part that is a key: `t.a.title.toUpperCase()`.
    for (var length = names.length; length > 0; length--) {
      final key = names.take(length).join('.');
      if (keys.contains(key)) {
        add(key, match.end - 1);
        break;
      }
    }
  }
}

final RegExp _easyLiteral = RegExp(
  r'''(['"])((?:(?!\1)[^\\\n$])+)\1\s*\.\s*(?:tr|plural)\(|'''
  r'''(?<![\w$])(?:tr|plural)\(\s*(['"])((?:(?!\3)[^\\\n$])+)\3''',
);
final RegExp _generatedKey = RegExp(
  r'(?<![\w$.])LocaleKeys\s*\.\s*([A-Za-z_]\w*)',
);
final RegExp _nonIdentifier = RegExp(r'\W');

/// Plural and gender forms that one key stands for.
const List<String> _forms = [
  'zero', 'one', 'two', 'few', 'many', 'other', 'male', 'female', //
];

/// `'a.b'.tr()`, `tr('a.b')`, `plural(..)` and `LocaleKeys.a_b`.
void _easyUses(String source, Set<String> keys, _AddUse add) {
  void addKey(String key, int offset) {
    if (keys.contains(key)) return add(key, offset);
    for (final form in _forms) {
      if (keys.contains('$key.$form')) add('$key.$form', offset);
    }
  }

  if (_imports(source, 'package:easy_localization/')) {
    for (final match in _easyLiteral.allMatches(source)) {
      addKey((match[2] ?? match[4])!, match.start);
    }
  }
  if (!source.contains('LocaleKeys')) return;
  final generated = <String, String>{};
  for (final key in keys) {
    final parts = key.split('.');
    final base = _forms.contains(parts.last)
        ? parts.sublist(0, parts.length - 1)
        : parts;
    final name = base.join('.');
    generated[name.replaceAll(_nonIdentifier, '_')] = name;
  }
  for (final match in _generatedKey.allMatches(source)) {
    final key = generated[match[1]!];
    if (key != null) addKey(key, match.start);
  }
}

final RegExp _getxLiteral = RegExp(
  r'''(['"])((?:(?!\1)[^\\\n$])+)\1\s*\.\s*tr(?:Params|Plural|PluralParams|Args)?\b''',
);
final RegExp _getxConstant = RegExp(
  r'(?<![\w$.])([A-Z]\w*\s*\.\s*[A-Za-z_]\w*)\s*\.\s*'
  r'tr(?:Params|Plural|PluralParams|Args)?\b',
);

/// Static string constants by `Class.name`, and top-level ones by name.
Map<String, String> _stringConstants(List<Map<String, Object?>> ir) => {
  for (final file in ir)
    for (final variable in (file['vars'] as List<Object?>?) ?? const [])
      if (variable is Map && variable['s'] is String)
        '${variable['n']}': '${variable['s']}',
};

/// `'key'.tr` and `Keys.name.tr`, in files that import GetX.
void _getxUses(
  String source,
  Set<String> keys,
  Map<String, String> constants,
  _AddUse add,
) {
  if (!_imports(source, 'package:get/')) return;
  for (final match in _getxLiteral.allMatches(source)) {
    if (keys.contains(match[2])) add(match[2]!, match.start);
  }
  for (final match in _getxConstant.allMatches(source)) {
    final key = constants[match[1]!.replaceAll(RegExp(r'\s'), '')];
    if (key != null && keys.contains(key)) add(key, match.start);
  }
}
