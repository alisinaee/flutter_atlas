/// Measures area and layer agreement against golden code maps for the
/// reference apps and prints disagreements grouped by folder.
///
/// Usage: `dart run tool/area_agreement.dart [app ...]`
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/code/code_map.dart';
import 'package:path/path.dart' as p;

const Map<String, String> _referenceRepos = {
  'shop': 'Flutter-TDD-Clean-Architecture-E-Commerce-App',
  'lichess': 'mobile',
  'wonderous': 'flutter-wonderous-app',
};

void main(List<String> args) {
  final apps = args.isEmpty ? _referenceRepos.keys.toList() : args;
  for (final app in apps) {
    final repo = _referenceRepos[app];
    if (repo == null) {
      stderr.writeln(
        'Unknown app "$app" (expected one of ${_referenceRepos.keys.join(', ')})',
      );
      exitCode = 64;
      return;
    }
    _evaluateApp(app, repo);
  }
}

void _evaluateApp(String app, String repo) {
  final irFile = File('.reference/golden/$app.ir.json');
  final mapFile = File('.reference/golden/$app.map.json');
  final goldenFile = File('.reference/golden/$app.code.json');
  final projectRoot = '.reference/apps/$repo';

  final rawIr = jsonDecode(irFile.readAsStringSync()) as List<Object?>;
  final ir = [for (final item in rawIr) Map<String, Object?>.from(item as Map)];
  final map = Map<String, Object?>.from(
    jsonDecode(mapFile.readAsStringSync()) as Map,
  );
  final golden = Map<String, Object?>.from(
    jsonDecode(goldenFile.readAsStringSync()) as Map,
  );

  final actual = buildCodeMap(ir: ir, map: map, projectRoot: projectRoot);

  final goldenFiles = {
    for (final item in golden['files'] as List<Object?>)
      (item as Map)['f'] as String: Map<String, Object?>.from(item),
  };
  final actualFiles = [
    for (final item in actual['files'] as List<Object?>)
      Map<String, Object?>.from(item as Map),
  ];

  var areaAgree = 0;
  var layerAgree = 0;
  var total = 0;

  final areaDisagreements =
      <(String folder, String expected, String got), int>{};
  final layerDisagreements =
      <(String folder, String expected, String got), int>{};

  for (final entry in actualFiles) {
    final file = entry['f'] as String;
    final goldenEntry = goldenFiles[file];
    if (goldenEntry == null) {
      continue;
    }
    total++;

    final folder = p.posix.dirname(file);
    final expectedArea = goldenEntry['a'] as String;
    final actualArea = entry['a'] as String;
    if (expectedArea == actualArea) {
      areaAgree++;
    } else {
      final key = (folder, expectedArea, actualArea);
      areaDisagreements[key] = (areaDisagreements[key] ?? 0) + 1;
    }

    final expectedLayer = goldenEntry['y'] as String;
    final actualLayer = entry['y'] as String;
    if (expectedLayer == actualLayer) {
      layerAgree++;
    } else {
      final key = (folder, expectedLayer, actualLayer);
      layerDisagreements[key] = (layerDisagreements[key] ?? 0) + 1;
    }
  }

  final areaPct = total == 0 ? 0.0 : (100.0 * areaAgree / total);
  final layerPct = total == 0 ? 0.0 : (100.0 * layerAgree / total);

  stdout.writeln('=== $app ($total files) ===');
  stdout.writeln(
    'area agreement:  $areaAgree/$total (${areaPct.toStringAsFixed(1)}%)',
  );
  stdout.writeln(
    'layer agreement: $layerAgree/$total (${layerPct.toStringAsFixed(1)}%)',
  );

  _printDisagreements('area', areaDisagreements);
  _printDisagreements('layer', layerDisagreements);
}

void _printDisagreements(
  String label,
  Map<(String folder, String expected, String got), int> counts,
) {
  if (counts.isEmpty) {
    stdout.writeln('  $label disagreements: none');
    return;
  }
  final sorted = counts.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  stdout.writeln('  $label disagreements by folder:');
  for (final entry in sorted) {
    final (folder, expected, got) = entry.key;
    stdout.writeln(
      '    ${entry.value.toString().padLeft(3)}x $folder: golden="$expected" actual="$got"',
    );
  }
}
