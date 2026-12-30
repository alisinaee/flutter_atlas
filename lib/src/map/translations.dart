/// Detects hardcoded user-visible strings and summarizes ARB translation files
/// under `lib/l10n/`.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:path/path.dart' as p;

import '../texts/package_texts.dart';
import '../types/analysis.dart';
import 'ir_types.dart';
import 'symbol_index.dart';

/// A hardcoded string literal likely displayed to the user.
class HardcodedText {
  const HardcodedText({
    required this.text,
    required this.owner,
    required this.file,
    required this.line,
  });

  final String text;
  final String owner;
  final String file;
  final int line;
}

/// Translation completeness metrics for a single locale.
class LanguageCoverage {
  const LanguageCoverage({
    required this.code,
    required this.translatedCount,
    required this.sameAsBaseCount,
  });

  final String code;
  final int translatedCount;
  final int sameAsBaseCount;
}

/// A sample translation key with its values across representative locales.
class TranslationSample {
  const TranslationSample({required this.key, required this.values});

  final String key;
  final Map<String, String?> values;
}

/// Project-level localization summary parsed from `lib/l10n/*.arb`.
class I18nSummary {
  const I18nSummary({
    required this.totalKeys,
    required this.languages,
    required this.unusedCount,
    required this.unusedSample,
    required this.samples,
    required this.rtlLocales,
  });

  final int totalKeys;
  final List<LanguageCoverage> languages;
  final int unusedCount;
  final List<String> unusedSample;
  final List<TranslationSample> samples;
  final List<String> rtlLocales;
}

/// Combined translation and hardcoded-text analysis.
class TranslationAnalysis {
  const TranslationAnalysis({
    required this.hardcodedTexts,
    required this.i18n,
    required this.localizationKeyPattern,
    this.packageUses = const [],
  });

  /// Keys of translation packages, where they are used.
  final List<TextUse> packageUses;

  final List<HardcodedText> hardcodedTexts;
  final I18nSummary? i18n;
  final RegExp localizationKeyPattern;
}

/// Analyzes hardcoded UI strings and `lib/l10n/*.arb` translation files.
TranslationAnalysis analyzeTranslations({
  required SymbolIndex index,
  required Map<String, String> sourceByFile,
  required String projectRoot,
  List<Map<String, Object?>> rawIr = const [],
  Analysis? analysis,
}) {
  final accessors = index.findLocalizationsAccessors();
  final escapedAccessors = accessors.map(RegExp.escape).join('|');
  final locKeyPattern = RegExp(
    '(?:$escapedAccessors|AppLocalizations\\.of\\(context\\)!?|S\\.of\\(context\\))\\.(\\w+)',
  );
  final skipLocPattern = RegExp(
    '^(?:assets/|packages?:|https?://|/)|\\.(?:png|svg|jpg|json)\$|$escapedAccessors',
  );

  final hardcoded = _extractHardcodedTexts(index, skipLocPattern);
  final package = PackageTexts.read(projectRoot, rawIr, analysis);
  final packageUses = package.uses(sourceByFile, rawIr);
  final i18n =
      _analyzeArbFiles(projectRoot, sourceByFile) ??
      _summarizePackage(package.tables, packageUses);

  return TranslationAnalysis(
    hardcodedTexts: hardcoded,
    i18n: i18n,
    localizationKeyPattern: locKeyPattern,
    packageUses: packageUses,
  );
}

/// Extracts sorted unique localization keys referenced in [files].
List<String> findLocalizationKeys(
  Iterable<String> files,
  Map<String, String> sourceByFile,
  RegExp locKeyPattern,
) {
  final keys = <String>{};
  for (final file in files) {
    final content = sourceByFile[file] ?? '';
    for (final match in locKeyPattern.allMatches(content)) {
      keys.add(match.group(1)!);
    }
  }
  return keys.toList()..sort();
}

List<HardcodedText> _extractHardcodedTexts(
  SymbolIndex index,
  RegExp skipPattern,
) {
  final seen = <(String, int, String), HardcodedText>{};

  for (final file in index.files) {
    if (file.file.contains('_tools') || file.file.contains('debug')) continue;
    for (final str in file.strings) {
      final stripped = str.value.replaceAll(_interpolationPattern, '');
      if (!_humanTextPattern.hasMatch(stripped) ||
          skipPattern.hasMatch(str.value)) {
        continue;
      }

      final call = str.call ?? '';
      final arg = str.arg ?? '';
      final owner = nonEmpty(str.enclosingClass) != null
          ? index.ownerWidget(str.enclosingClass!)
          : null;
      final isWidget = owner != null && index.widgets.contains(owner);
      final isShowCall = _showWidgetOrToastPattern.hasMatch(call);

      final matchesShow =
          isShowCall &&
          (arg.isEmpty ||
              _labelArgs.contains(arg) ||
              arg == 'text' ||
              (arg == '#1' && call.contains('nack')));
      final matchesLabeledCall =
          _labelArgs.contains(arg) &&
          call.isNotEmpty &&
          !_ignoredLogOrKeyPattern.hasMatch(call) &&
          _widgetOrShowCallPattern.hasMatch(call);
      final matchesBoundVar =
          isWidget &&
          nonEmpty(str.bind) != null &&
          _sentenceLikePattern.hasMatch(stripped.trim()) &&
          _textBindNamePattern.hasMatch(str.bind!);

      if ((matchesShow || matchesLabeledCall || matchesBoundVar) &&
          (isWidget || isShowCall)) {
        final item = HardcodedText(
          text: takePrefix(str.value, 110),
          owner: owner ?? file.file.split('/').last,
          file: file.file,
          line: str.line,
        );
        seen.putIfAbsent((item.file, item.line, item.text), () => item);
      }
    }
  }

  return seen.values.toList();
}

/// Where `flutter gen-l10n` reads from: `arb-dir` and `template-arb-file` of
/// `l10n.yaml`, or its documented defaults.
({String arbDir, String template}) _l10nConfig(String projectRoot) {
  final file = File(p.join(projectRoot, 'l10n.yaml'));
  final text = file.existsSync() && _isInside(projectRoot, file)
      ? file.readAsStringSync()
      : '';
  String? value(String key) => RegExp(
    '^$key:[ \t]*["\']?([^"\'#\r\n]+)',
    multiLine: true,
  ).firstMatch(text)?.group(1)?.trim();
  return (
    arbDir: value('arb-dir') ?? p.join('lib', 'l10n'),
    template: value('template-arb-file') ?? 'app_en.arb',
  );
}

/// Whether [entity] stays in the project after following links.
bool _isInside(String projectRoot, FileSystemEntity entity) => p.isWithin(
  Directory(projectRoot).resolveSymbolicLinksSync(),
  entity.resolveSymbolicLinksSync(),
);

I18nSummary? _analyzeArbFiles(
  String projectRoot,
  Map<String, String> sourceByFile,
) {
  final config = _l10nConfig(projectRoot);
  final l10nDir = Directory(p.join(projectRoot, config.arbDir));
  if (!l10nDir.existsSync() || !_isInside(projectRoot, l10nDir)) return null;

  final arbFiles =
      l10nDir
          .listSync(followLinks: false)
          .whereType<File>()
          .where((f) => f.path.endsWith('.arb'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  if (arbFiles.isEmpty) return null;

  final tables = <String, Map<String, String>>{};
  String? templateLocale;
  for (final file in arbFiles) {
    if (!_isInside(projectRoot, file)) continue;
    final baseName = p.basename(file.path);
    final stem = baseName.substring(0, baseName.length - 4);
    final underscoreIdx = stem.indexOf('_');
    final locale = underscoreIdx >= 0
        ? stem.substring(underscoreIdx + 1)
        : stem;
    if (baseName == config.template) templateLocale = locale;
    final decoded = jsonDecode(file.readAsStringSync());
    if (decoded is! Map<Object?, Object?>) continue;
    tables[locale] = {
      for (final entry in decoded.entries)
        if (!entry.key.toString().startsWith('@') && entry.value is String)
          entry.key.toString(): entry.value! as String,
    };
  }

  if (tables.isEmpty) return null;
  final allSource = sourceByFile.values.join(' ');
  final usedIds = <String>{
    for (final m in _memberAccessPattern.allMatches(allSource)) m.group(1)!,
  };

  return _summarize(tables, templateLocale, usedIds);
}

/// The summary of a translation package's files, used when there are no ARB
/// files.
I18nSummary? _summarizePackage(TranslationTables found, List<TextUse> uses) {
  if (found.byLanguage.isEmpty) return null;
  final used = {for (final use in uses) use.key};
  return _summarize(found.byLanguage, found.baseLanguage, used);
}

I18nSummary _summarize(
  Map<String, Map<String, String>> tables,
  String? templateLocale,
  Set<String> usedIds,
) {
  final baseTable =
      tables[templateLocale] ?? tables['en'] ?? tables.values.first;
  final unusedKeys = [
    for (final key in baseTable.keys)
      if (!usedIds.contains(key)) key,
  ];

  final rawLangs = [
    for (final entry in tables.entries)
      LanguageCoverage(
        code: entry.key,
        translatedCount: entry.value.keys.where(baseTable.containsKey).length,
        sameAsBaseCount: entry.value.entries
            .where(
              (e) =>
                  baseTable.containsKey(e.key) && e.value == baseTable[e.key],
            )
            .length,
      ),
  ];
  final sortedLangs = stableSort(
    rawLangs,
    (a, b) => (-a.translatedCount).compareTo(-b.translatedCount),
  );

  final threshold = math.max(2.0, tables.length * 0.7);
  final candidateKeys = <String>[];
  for (final entry in baseTable.entries) {
    final key = entry.key;
    final value = entry.value;
    if (!usedIds.contains(key)) continue;
    if (value.length <= 8 || value.length >= 48) continue;
    if (value.contains('{')) continue;
    final presentIn = tables.values
        .where((table) => table.containsKey(key))
        .length;
    if (presentIn >= threshold) {
      candidateKeys.add(key);
    }
  }

  final picked = <String>[];
  final limit = math.min(60, candidateKeys.length);
  for (var i = 0; i < limit; i += 12) {
    picked.add(candidateKeys[i]);
  }

  final displayLocales = [
    for (final code in _sampleLocaleOrder)
      if (tables.containsKey(code)) code,
  ];
  final samples = [
    for (final key in picked)
      TranslationSample(
        key: key,
        values: {for (final code in displayLocales) code: tables[code]?[key]},
      ),
  ];

  final rtlLocales = [
    for (final code in tables.keys)
      if (_rtlLanguages.contains(code.split('_').first)) code,
  ];

  return I18nSummary(
    totalKeys: baseTable.length,
    languages: sortedLangs,
    unusedCount: unusedKeys.length,
    unusedSample: takeList(unusedKeys, 8),
    samples: samples,
    rtlLocales: rtlLocales,
  );
}

const Set<String> _labelArgs = {
  'title',
  'titleText',
  'label',
  'hint',
  'hintText',
  'labelText',
  'tooltip',
  'text',
  'semanticLabel',
  'subtitle',
  'message',
  'status',
  'helperText',
  'errorText',
  'semanticsLabel',
  'content',
  'header',
  'headerText',
  'description',
  'msg',
  'placeholder',
  'prefixText',
  'suffixText',
  'counterText',
  'badgeLabel',
  'validator',
  'buttonText',
  'caption',
};

const List<String> _sampleLocaleOrder = [
  'en',
  'fa',
  'ar',
  'de',
  'es',
  'ja',
  'zh',
  'ru',
  'fr',
];

const Set<String> _rtlLanguages = {'ar', 'fa', 'he', 'ur', 'ckb'};

final RegExp _interpolationPattern = RegExp(r'\$\{[^}]*\}|\$\w+|\{[^}]*\}');
final RegExp _humanTextPattern = RegExp(r'[A-Za-z]{2}|[$€£%]');
final RegExp _showWidgetOrToastPattern = RegExp(
  r'(^|\.)(Text|Text\.rich|TextSpan|SelectableText|AutoSizeText|RichText|Tooltip)$|(^|\.)(show(Error|Success|Info|Toast|SnackBar|Loading|ErrorSnackBar)|snackBar\.show)$',
);
final RegExp _ignoredLogOrKeyPattern = RegExp(
  r'(^|\.)(log|print|debugPrint|severe|warning|fine|info|Exception|RegExp|Key|ValueKey|Uri)$',
);
final RegExp _widgetOrShowCallPattern = RegExp(
  r'^(?:(.*\.)?_?[A-Z]\w*(\.\w+)?$|show)',
);
final RegExp _sentenceLikePattern = RegExp(r'^[A-Z].* ');
final RegExp _textBindNamePattern = RegExp(
  r'message|text|title|label|error',
  caseSensitive: false,
);
final RegExp _memberAccessPattern = RegExp(r'\.\s*(\w+)');
