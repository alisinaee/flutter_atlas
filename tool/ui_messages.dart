/// Finds the texts of the report page and checks their translations.
///
/// The English text in `web/index.html` and `web/js/*.js` is the key of each
/// catalog in `web/i18n/<language>.json`. Run without arguments to list what is
/// missing, unused or wrong; pass `--sources` to print the keys as JSON.
library;

import 'dart:convert';
import 'dart:io';

/// Folder of the translation catalogs, one `<language>.json` each.
const String catalogFolder = 'web/i18n';

/// Plural forms a language needs; the others use one text for every count.
const Map<String, Set<String>> pluralForms = {
  'ar': {'one', 'two', 'few', 'many', 'other'},
  'de': {'one', 'other'},
  'es': {'one', 'other'},
  'fr': {'one', 'other'},
  'pt-BR': {'one', 'other'},
  'ru': {'one', 'few', 'many', 'other'},
};

final RegExp _anyCall = RegExp(r'(?<!function )\b(?:msg|msgNodes|plural)\(');
final RegExp _textCall = RegExp(
  r"\b(?:msg|msgNodes)\(\s*'((?:[^'\\]|\\.)*)'\s*[,)]",
);
final RegExp _pluralCall = RegExp(
  r"\bplural\(\s*'((?:[^'\\]|\\.)*)',\s*'((?:[^'\\]|\\.)*)'\s*,",
);
final RegExp _comment = RegExp(r'/\*.*?\*/', dotAll: true);
final RegExp _markedText = RegExp(
  r'<\w+[^>]*\sdata-msg(?=[\s>])[^>]*>([^<]*)<',
);
final RegExp _markedAttributes = RegExp(
  r'<\w+[^>]*\sdata-msg-attrs="([^"]*)"[^>]*>',
);
final RegExp _slot = RegExp(r'\{\w+\}');

/// The texts of the page: every key, and which of them are counted.
class UiMessages {
  /// Creates the list of [keys]; [singulars] maps a counted key to its "one".
  const UiMessages(this.keys, this.singulars, this.problems);

  /// English texts in the order the page uses them, without repeats.
  final List<String> keys;

  /// The singular text of each counted key.
  final Map<String, String> singulars;

  /// Calls whose text is not a plain literal, so it cannot be translated.
  final List<String> problems;
}

/// Reads the texts of the page from `web/`.
UiMessages readUiMessages() {
  final keys = <String>{};
  final singulars = <String, String>{};
  final problems = <String>[];
  final html = File('web/index.html').readAsStringSync();
  keys.addAll(_templateTexts(html));

  final scripts = Directory('web/js').listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final script in scripts) {
    final source = script.readAsStringSync().replaceAll(_comment, '');
    final calls = _anyCall.allMatches(source).length;
    final texts = _textCall.allMatches(source).toList();
    final plurals = _pluralCall.allMatches(source).toList();
    if (calls != texts.length + plurals.length) {
      problems.add(
        '${script.path}: ${calls - texts.length - plurals.length} call(s) '
        'without a single-quoted text',
      );
    }
    keys.addAll([for (final match in texts) _unescape(match[1]!)]);
    for (final match in plurals) {
      final key = _unescape(match[2]!);
      keys.add(key);
      singulars[key] = _unescape(match[1]!);
    }
  }
  return UiMessages(keys.toList(), singulars, problems);
}

/// Reads the catalogs of `web/i18n`, by language.
Map<String, Map<String, Object?>> readCatalogs() {
  final folder = Directory(catalogFolder);
  if (!folder.existsSync()) return const {};
  final files = folder.listSync().whereType<File>().where(
    (file) => file.path.endsWith('.json'),
  );
  final catalogs = {
    for (final file in files)
      file.uri.pathSegments.last.replaceFirst('.json', ''):
          jsonDecode(file.readAsStringSync()) as Map<String, Object?>,
  };
  return Map.fromEntries(
    catalogs.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
  );
}

/// What is wrong with the [catalog] of [language], one line per problem.
List<String> checkCatalog(
  String language,
  Map<String, Object?> catalog,
  UiMessages messages,
) {
  return [
    for (final key in messages.keys)
      if (!catalog.containsKey(key))
        'missing: $key'
      else
        ..._checkEntry(language, key, catalog[key], messages),
    for (final key in catalog.keys)
      if (!messages.keys.contains(key)) 'unused: $key',
  ];
}

Iterable<String> _checkEntry(
  String language,
  String key,
  Object? entry,
  UiMessages messages,
) sync* {
  final needed = pluralForms[language];
  final counted = messages.singulars.containsKey(key) && needed != null;
  if (counted) {
    if (entry is! Map<String, Object?> ||
        !entry.keys.toSet().containsAll(needed)) {
      yield 'needs the forms ${needed.join(', ')}: $key';
      return;
    }
  } else if (entry is! String) {
    yield 'must be one text: $key';
    return;
  }
  final forms = entry is Map<String, Object?> ? entry : {'other': entry};
  for (final form in forms.entries) {
    final text = form.value;
    if (text is! String || text.trim().isEmpty) {
      yield 'empty: $key';
      continue;
    }
    // Arabic names one and two without a number.
    final mayDropCount = language == 'ar' && {'one', 'two'}.contains(form.key);
    if (!_sameSlots(key, text, mayDropCount: mayDropCount)) {
      yield 'different {slots}: $key -> $text';
    }
  }
}

bool _sameSlots(String source, String text, {required bool mayDropCount}) {
  Set<String> slots(String value) => {
    for (final match in _slot.allMatches(value))
      if (!mayDropCount || match[0] != '{n}') match[0]!,
  };
  final expected = slots(source);
  final actual = slots(text);
  return expected.length == actual.length && expected.containsAll(actual);
}

Iterable<String> _templateTexts(String html) sync* {
  for (final match in _markedText.allMatches(html)) {
    yield match[1]!;
  }
  for (final match in _markedAttributes.allMatches(html)) {
    for (final name in match[1]!.split(' ')) {
      final value = RegExp('\\s$name="([^"]*)"').firstMatch(match[0]!);
      if (value != null) yield value[1]!;
    }
  }
}

String _unescape(String literal) => literal
    .replaceAll(r'\n', '\n')
    .replaceAllMapped(RegExp(r'\\(.)'), (match) => match[1]!);

void main(List<String> args) {
  final messages = readUiMessages();
  if (args.contains('--sources')) {
    stdout.writeln(
      const JsonEncoder.withIndent(' ').convert({
        for (final key in messages.keys) key: messages.singulars[key] ?? '',
      }),
    );
    return;
  }
  final problems = [
    ...messages.problems,
    for (final MapEntry(key: language, value: catalog)
        in readCatalogs().entries)
      for (final problem in checkCatalog(language, catalog, messages))
        '$language: $problem',
  ];
  problems.forEach(stdout.writeln);
  stdout.writeln('${messages.keys.length} texts, ${problems.length} problems.');
  if (problems.isNotEmpty) exitCode = 1;
}
