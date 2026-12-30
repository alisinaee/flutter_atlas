/// Lists the texts people see: translations with the places that use them, and
/// texts written directly in code.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../scan/parsed_sources.dart';
import 'line_finder.dart';
import 'package_texts.dart';

final RegExp _member = RegExp(r'\.\s*([A-Za-z_]\w*)');
final RegExp _lookup = RegExp(
  r'''(?:\btr\(\s*|\btranslate\(\s*|\bt\(\s*)?(['"])([\w.\-]+)\1(?:\.tr\b|\s*[,)])''',
);
final RegExp _letters = RegExp(r'\p{L}', unicode: true);
final RegExp _nonLatinLetters = RegExp(
  r'(?!\p{Script=Latin})\p{L}',
  unicode: true,
);
final RegExp _wholeNameIsLocale = RegExp(r'^[a-z]{2,3}(?:[_-][A-Z]\w{1,3})?$');
final RegExp _localeAfterPrefix = RegExp(
  r'[_-]([a-z]{2,3}(?:[_-][A-Z]\w{1,3})?)$',
);

/// Builds the `texts` section of the code map.
///
/// [files] is the ordered file list of the map; places are written as
/// `[file index, line]`. [ir] supplies the string literals, and [parsed], when
/// given, the text of the files it holds.
Map<String, Object?> buildTextCatalog({
  required String projectRoot,
  required List<String> files,
  required List<Map<String, Object?>> ir,
  ParsedSources? parsed,
}) {
  final tables = _readTranslations(projectRoot);
  final keys = {for (final table in tables.values) ...table.keys};
  final package = PackageTexts.read(projectRoot, ir, null, parsed);
  final uses = <String, List<List<int>>>{};
  final receivers = <String, _ReceiverUse>{};
  final sources = <int, String>{};

  for (var i = 0; i < files.length; i++) {
    final source =
        parsed?.content(files[i]) ??
        _readInside(projectRoot, p.join(projectRoot, files[i]));
    if (source == null || _isGeneratedLocalization(source)) continue;
    sources[i] = source;
    if (keys.isEmpty) continue;
    for (final match in _member.allMatches(source)) {
      final receiver = _receiverBefore(source, match.start);
      if (receiver == null || !_localizationName.hasMatch(receiver)) continue;
      receivers
          .putIfAbsent(receiver, _ReceiverUse.new)
          .add(match.group(1)!, keys);
    }
  }
  if (keys.isNotEmpty) {
    sources.forEach((index, source) {
      _collectUses(index, source, keys, receivers, uses);
    });
  }

  final looked = _addPackageTexts(
    package,
    ir,
    files,
    sources,
    tables,
    keys,
    uses,
  );

  final languages = tables.keys.toList()
    ..sort((a, b) => tables[b]!.length.compareTo(tables[a]!.length));
  return {
    'langs': languages,
    'keys': [
      for (final key in keys)
        {
          'k': key,
          'v': {
            for (final language in languages)
              if (tables[language]![key] case final String value)
                language: value,
          },
          if (uses[key] case final List<List<int>> places) 'u': places,
        },
    ],
    'fixed': _fixedTexts(files, ir, sources, package.tableLines, looked),
    if (package.tables.problems.isNotEmpty)
      'unres': [
        for (final problem in package.tables.problems)
          {'f': problem.file, 'l': problem.line, 'why': problem.why},
      ],
  };
}

/// Merges the translations and uses of translation packages into the catalog.
/// Returns the keys each place looks up.
Set<(String, String, int)> _addPackageTexts(
  PackageTexts package,
  List<Map<String, Object?>> ir,
  List<String> files,
  Map<int, String> sources,
  Map<String, Map<String, String>> tables,
  Set<String> keys,
  Map<String, List<List<int>>> uses,
) {
  if (package.tables.byLanguage.isEmpty) return const {};
  for (final MapEntry(key: language, value: texts)
      in package.tables.byLanguage.entries) {
    (tables[language] ??= {}).addAll(texts);
  }
  keys.addAll(package.tables.keys);
  final indexOf = {for (var i = 0; i < files.length; i++) files[i]: i};
  final found = package.uses({
    for (final entry in sources.entries) files[entry.key]: entry.value,
  }, ir);
  for (final use in found) {
    final place = [indexOf[use.file]!, use.line];
    final places = uses.putIfAbsent(use.key, () => []);
    if (!places.any((p) => p[0] == place[0] && p[1] == place[1])) {
      places.add(place);
    }
  }
  for (final places in uses.values) {
    places.sort((a, b) => a[0] != b[0] ? a[0] - b[0] : a[1] - b[1]);
  }
  return {for (final use in found) (use.key, use.file, use.line)};
}

/// How often the members read from one name are translation keys.
class _ReceiverUse {
  final Set<String> _matching = {};
  final Set<String> _all = {};

  void add(String member, Set<String> keys) {
    _all.add(member);
    if (keys.contains(member)) _matching.add(member);
  }

  /// `locale.title` is a text; `user.title` is not, even when a translation is
  /// also called `title`. Localization objects read little except keys.
  bool get isLocalization =>
      _matching.isNotEmpty && _matching.length >= _all.length * 0.75;
}

final RegExp _localizationName = RegExp(
  r'^(?:l10n|loc|locale|localization|localizations|translations?|strings|'
  r'S|current|LocaleKeys|\w*[lL]10n|\w*Localizations?|of)$',
);

void _collectUses(
  int index,
  String source,
  Set<String> keys,
  Map<String, _ReceiverUse> receivers,
  Map<String, List<List<int>>> uses,
) {
  final lines = LineFinder(source);
  final seen = <(String, int)>{};
  void add(String key, int offset) {
    final line = lines.lineAt(offset);
    if (seen.add((key, line))) {
      uses.putIfAbsent(key, () => []).add([index, line]);
    }
  }

  for (final match in _member.allMatches(source)) {
    final key = match.group(1)!;
    if (!keys.contains(key)) continue;
    final receiver = _receiverBefore(source, match.start);
    if (receiver != null &&
        (receivers[receiver]?.isLocalization ?? false) &&
        !lines.isComment(match.start)) {
      add(key, match.end - 1);
    }
  }
  if (!source.contains('.tr') && !source.contains('tr(')) return;
  for (final match in _lookup.allMatches(source)) {
    if (keys.contains(match.group(2)!)) add(match.group(2)!, match.start);
  }
}

/// The name a member is read from: `l10n` in `context.l10n?.title`, `of` in
/// `S.of(context)!.title`. [dot] is the offset of the dot.
String? _receiverBefore(String source, int dot) {
  bool isSpace(int unit) =>
      unit == 0x20 || unit == 0x0a || unit == 0x0d || unit == 0x09;
  bool isWord(int unit) =>
      (unit >= 0x30 && unit <= 0x39) ||
      (unit >= 0x41 && unit <= 0x5a) ||
      (unit >= 0x61 && unit <= 0x7a) ||
      unit == 0x5f;
  var end = dot;
  while (end > 0 &&
      (isSpace(source.codeUnitAt(end - 1)) ||
          source[end - 1] == '?' ||
          source[end - 1] == '!')) {
    end--;
  }
  if (end > 0 && source[end - 1] == ')') {
    final open = source.lastIndexOf('(', end - 1);
    if (open < 0 || end - open > 60) return null;
    end = open;
  }
  var start = end;
  while (start > 0 && isWord(source.codeUnitAt(start - 1))) {
    start--;
  }
  return start == end ? null : source.substring(start, end);
}

List<Map<String, Object?>> _fixedTexts(
  List<String> files,
  List<Map<String, Object?>> ir,
  Map<int, String> sources,
  TableLines tableLines,
  Set<(String, String, int)> looked,
) {
  final indexOf = {for (var i = 0; i < files.length; i++) files[i]: i};
  final seen = <(int, int, String)>{};
  final result = <Map<String, Object?>>[];
  for (final file in ir) {
    final index = indexOf[file['f']];
    if (index == null || !sources.containsKey(index)) continue;
    for (final raw in (file['strs'] as List<Object?>?) ?? const []) {
      if (raw is! Map) continue;
      final text = '${raw['s'] ?? raw['v'] ?? ''}'.trim();
      final line = raw['l'];
      if (line is! int ||
          !_isShownText(text, raw) ||
          tableLines.contains((file: files[index], line: line)) ||
          looked.contains((text, files[index], line))) {
        continue;
      }
      if (seen.add((index, line, text))) {
        result.add({'s': text, 'q': index, 'l': line});
      }
    }
  }
  return result;
}

const Set<String> _textCalls = {
  'Text',
  'SelectableText',
  'AutoSizeText',
  'TextSpan',
  'RichText',
};
const Set<String> _textArguments = {
  'title',
  'titleText',
  'label',
  'labelText',
  'hintText',
  'helperText',
  'errorText',
  'subtitle',
  'message',
  'tooltip',
  'semanticLabel',
  'content',
};

/// Texts in another script are written for people. Latin ones count only where
/// a widget shows them, since most are keys, paths and logs.
bool _isShownText(String text, Map<Object?, Object?> slot) {
  if (text.isEmpty || !_letters.hasMatch(text)) return false;
  final call = '${slot['call'] ?? slot['c'] ?? ''}'.split('.').first;
  if (RegExp(
    r'^(?:log|print|debugPrint|RegExp)',
    caseSensitive: false,
  ).hasMatch(call)) {
    return false;
  }
  if (_nonLatinLetters.hasMatch(text)) return true;
  final argument = '${slot['arg'] ?? slot['a'] ?? ''}';
  final visible = text.replaceAll(RegExp(r'\$\{[^}]*\}|\{[^}]*\}|\$\w+'), '');
  return _letters.hasMatch(visible) &&
      (_textCalls.contains(call) ||
          (_textArguments.contains(argument) && visible.trim().contains(' ')));
}

bool _isGeneratedLocalization(String source) {
  final head = source.length > 4000 ? source.substring(0, 4000) : source;
  return head.contains('LocalizationsDelegate') ||
      RegExp(r'class \w+ extends (?:\w*Localizations|S)\b').hasMatch(head);
}

/// Reads `.arb` files, or JSON files in a translations folder, by language.
Map<String, Map<String, String>> _readTranslations(String root) {
  final configured = _configuredFolder(root);
  final folders = [
    ?configured,
    for (final folder in const [
      'lib/l10n',
      'l10n',
      'assets/translations',
      'assets/i18n',
      'assets/lang',
      'assets/langs',
      'assets/locales',
      'assets/l10n',
      'assets/language',
      'lib/i18n',
    ])
      if (folder != configured) folder,
  ];
  for (final folder in folders) {
    final tables = _readFolder(root, folder);
    if (tables.values.any((table) => table.isNotEmpty)) {
      return tables..removeWhere((_, table) => table.isEmpty);
    }
  }
  return {};
}

String? _configuredFolder(String root) {
  final text = _readInside(root, p.join(root, 'l10n.yaml'));
  return text == null
      ? null
      : RegExp(
          r'''^arb-dir:[ \t]*["']?([^"'#\r\n]+)''',
          multiLine: true,
        ).firstMatch(text)?.group(1)?.trim();
}

Map<String, Map<String, String>> _readFolder(String root, String folder) {
  final directory = Directory(p.join(root, folder));
  if (!directory.existsSync()) return {};
  final tables = <String, Map<String, String>>{};
  final entries =
      directory.listSync(followLinks: false).whereType<File>().toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in entries) {
    final extension = p.extension(file.path);
    if (extension != '.arb' && extension != '.json') continue;
    final name = p.basenameWithoutExtension(file.path);
    final locale = _wholeNameIsLocale.hasMatch(name)
        ? name
        : _localeAfterPrefix.firstMatch(name)?.group(1);
    final text = _readInside(root, file.path);
    if (locale == null || text == null) continue;
    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) _flatten(decoded, '', tables[locale] ??= {});
    } on FormatException {
      // A broken translation file is the app's problem, not a reason to stop.
    }
  }
  return tables;
}

void _flatten(
  Map<Object?, Object?> node,
  String prefix,
  Map<String, String> out,
) {
  node.forEach((key, value) {
    if ('$key'.startsWith('@')) return;
    if (value is String) out['$prefix$key'] = value;
    if (value is Map) _flatten(value, '$prefix$key.', out);
  });
}

/// Reads [path] only when it stays inside [root] after following links.
String? _readInside(String root, String path) {
  try {
    final real = File(path).resolveSymbolicLinksSync();
    if (!p.isWithin(Directory(root).resolveSymbolicLinksSync(), real)) {
      return null;
    }
    return File(real).readAsStringSync();
  } on FileSystemException {
    return null;
  }
}
