/// Static health findings derived from the map (missing route arguments,
/// reachable UnimplementedError, missing Android INTERNET permission, local
/// base URLs, unused packages, and untranslated hardcoded texts).
library;

import 'api_calls.dart';
import 'ir_types.dart';
import 'packages.dart';
import 'platforms.dart';
import 'screens_nav.dart';
import 'state_holders.dart';
import 'symbol_index.dart';
import 'translations.dart';

/// A single actionable finding with severity, description, and evidence site.
class MapFinding {
  const MapFinding({
    required this.severity,
    required this.title,
    required this.detail,
    required this.file,
    required this.line,
    required this.rule,
  });

  final String severity;
  final String title;
  final String detail;
  final String file;
  final int line;
  final String rule;
}

/// Evaluates all map-stage static finding rules.
List<MapFinding> evaluateFindings({
  required SymbolIndex index,
  required NavigationAnalysis navigation,
  required List<UiTrigger> triggers,
  required Map<ApiSiteKey, ApiCall> apiCalls,
  required PlatformAnalysis platforms,
  required List<PackageEntry> packages,
  required TranslationAnalysis translations,
}) {
  final findings = <MapFinding>[];

  // 1. Route argument expected by target screen but omitted by caller.
  for (final edge in navigation.edges) {
    final expectedArg = navigation.screens[edge.toScreen]?.argumentType;
    if (nonEmpty(expectedArg) != null && nonEmpty(edge.argument) == null) {
      findings.add(
        MapFinding(
          severity: 'bug',
          title: '${edge.toScreen} opens without the $expectedArg it needs',
          detail:
              'The route casts its argument to $expectedArg, but this call sends none, so the cast fails when the user taps here.',
          file: edge.file,
          line: edge.line,
          rule: 'route-argument-missing',
        ),
      );
    }
  }

  // 2. UnimplementedError reachable from a UI trigger call chain.
  final unimplHits =
      <(String, String, String, int), List<(UiTrigger, List<String>)>>{};
  for (final trigger in triggers) {
    for (final (node, path) in _findUnimplementedThrows(trigger.trace)) {
      final key = (node.className, node.methodName, node.file, node.line);
      unimplHits.putIfAbsent(key, () => []).add((trigger, path));
    }
  }
  for (final entry in unimplHits.entries) {
    final (cls, method, file, line) = entry.key;
    final hits = entry.value;
    final reachedFrom = {
      for (final (t, _) in hits) '${t.widget}:${t.line}',
    }.toList()..sort();
    final samplePath = hits.first.$2.join(' → ');
    findings.add(
      MapFinding(
        severity: 'bug',
        title: '$cls.$method is reachable but not written yet',
        detail:
            'It throws UnimplementedError. Reached from: ${reachedFrom.join(', ')}. Path: $samplePath',
        file: file,
        line: line,
        rule: 'unimplemented-in-flow',
      ),
    );
  }

  // 3. API calls present without Android release INTERNET permission.
  if (apiCalls.isNotEmpty &&
      !platforms.android.permissions.contains('INTERNET')) {
    findings.add(
      MapFinding(
        severity: 'risk',
        title: 'Android release build has no INTERNET permission',
        detail:
            'The app makes ${apiCalls.length} kinds of API call, but INTERNET is only in the debug manifest. Unless a package adds it, a release build cannot reach the server.',
        file: 'android/app/src/main/AndroidManifest.xml',
        line: 1,
        rule: 'platform-permission',
      ),
    );
  }

  // 4. Hardcoded LAN/localhost base URL in a variable.
  for (final entry in index.vars.entries) {
    final str = entry.value.stringLiteral;
    if (str != null && _localUrlPattern.hasMatch(str)) {
      findings.add(
        MapFinding(
          severity: 'risk',
          title: 'API address points to a local network machine',
          detail: '${entry.key} = $str',
          file: entry.value.file,
          line: entry.value.line,
          rule: 'local-base-url',
        ),
      );
    }
  }

  // 5. Runtime dependencies never imported in lib/.
  final unimported = [
    for (final pkg in packages)
      if (!pkg.isDev && pkg.importCount == 0 && pkg.name != 'cupertino_icons')
        pkg.name,
  ];
  if (unimported.isNotEmpty) {
    findings.add(
      MapFinding(
        severity: 'note',
        title: '${unimported.length} packages are never imported in lib/',
        detail: unimported.join(', '),
        file: 'pubspec.yaml',
        line: 1,
        rule: 'package-not-imported',
      ),
    );
  }

  // 6. Hardcoded UI texts when the project has no l10n ARB files.
  if (translations.i18n == null && translations.hardcodedTexts.isNotEmpty) {
    findings.add(
      MapFinding(
        severity: 'note',
        title:
            '${translations.hardcodedTexts.length} texts are written directly in code',
        detail:
            'The project has no translation files, so none of these can be translated.',
        file: 'lib/',
        line: 0,
        rule: 'hard-coded-text',
      ),
    );
  }

  return findings;
}

Iterable<(TraceCallNode, List<String>)> _findUnimplementedThrows(
  TraceCallNode? node, [
  List<String> path = const [],
]) sync* {
  if (node == null) return;
  final currentPath = [...path, '${node.className}.${node.methodName}'];
  for (final step in node.children) {
    if (step is TraceThrowStep &&
        step.thrown.startsWith('UnimplementedError')) {
      yield (node, currentPath);
    } else if (step is TraceCallNode) {
      yield* _findUnimplementedThrows(step, currentPath);
    }
  }
}

final RegExp _localUrlPattern = RegExp(
  r'^http://(192\.168|10\.|127\.|localhost)',
);
