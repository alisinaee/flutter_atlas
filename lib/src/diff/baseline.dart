import 'dart:convert';
import 'dart:io';

import '../atlas.dart';
import '../scan/atlas_exception.dart';
import 'finding_id.dart';

/// File name used when `--write-baseline` gets no `--baseline`.
const String defaultBaselineName = 'flutter_atlas_baseline.json';

/// Findings that are already known and should not fail a check.
class Baseline {
  const Baseline(this.counts);

  factory Baseline.of(Iterable<Finding> findings) =>
      Baseline(countFindingIds(findings));

  factory Baseline.load(String path) {
    try {
      final json = jsonDecode(File(path).readAsStringSync()) as Map;
      return Baseline(Map<String, int>.from(json['findings'] as Map));
    } on FileSystemException {
      throw AtlasException(
        'The baseline $path could not be read. Create it with: '
        'flutter_atlas check --write-baseline',
      );
    } on Object {
      throw AtlasException(
        'The baseline $path is not a baseline file. Create it again with: '
        'flutter_atlas check --write-baseline',
      );
    }
  }

  /// Identity (see [findingIds]) to number of affected places.
  final Map<String, int> counts;

  /// The findings of [current] that have a place this baseline does not cover.
  List<Finding> newFindings(List<Finding> current) {
    final now = countFindingIds(current);
    return [
      for (final finding in current)
        if (findingIds(finding).keys.any((id) => now[id]! > (counts[id] ?? 0)))
          finding,
    ];
  }

  void save(String path) {
    final sorted = {
      for (final id in counts.keys.toList()..sort()) id: counts[id],
    };
    File(path)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert({'version': 1, 'findings': sorted})}\n',
      );
  }
}
