import '../atlas.dart';

/// How many findings the scan summary lists.
const int _topFindings = 5;

const Map<String, String> _coverageLabels = {
  'files': 'files read without errors',
  'routes': 'navigation targets resolved',
  'api': 'API call addresses resolved',
  'trig': 'UI actions traced',
};

/// Coverage per category as `resolved` and `total`. Never combined.
Map<String, ({int resolved, int total})> coverageOf(Atlas atlas) {
  final coverage = atlas.map['cov'];
  if (coverage is! Map) return const {};
  return {
    for (final key in _coverageLabels.keys)
      if (coverage[key] case [final int total, final int resolved])
        key: (resolved: resolved, total: total),
  };
}

/// Number of findings per severity name.
Map<String, int> severityCounts(List<Finding> findings) => {
  for (final severity in Severity.values)
    severity.name: findings.where((f) => f.severity == severity).length,
};

/// `severity rule title (file:line)` on one line.
String findingLine(Finding finding) {
  final place = finding.evidence.first;
  return '${finding.severity.name.padRight(4)} ${finding.rule}: '
      '${oneLine(finding.title)} (${place.file}:${place.line})';
}

/// Removes control characters, so project text cannot steer the terminal.
String oneLine(String text) => text.replaceAll(
  RegExp(r'[\x00-\x1F\x7F-\x9F\u202A-\u202E\u2066-\u2069]'),
  ' ',
);

/// The text printed after a scan.
String scanSummary(Atlas atlas) {
  int count(String key) => (atlas.map[key] as List?)?.length ?? 0;
  final counts = severityCounts(atlas.findings);
  final out = StringBuffer()
    ..writeln(
      '${oneLine(atlas.meta.name)}: '
      '${(atlas.code['files'] as List?)?.length ?? 0} files, '
      '${count('screens')} screens, ${count('logic')} state holders, '
      '${count('api')} API calls, ${count('store')} storage calls',
    )
    ..writeln('Coverage (resolved of total):');
  for (final MapEntry(:key, :value) in coverageOf(atlas).entries) {
    out.writeln(
      '  ${_coverageLabels[key]}: ${value.resolved} of ${value.total}',
    );
  }
  out.writeln(
    'Findings: ${counts['bug']} bug, ${counts['risk']} risk, '
    '${counts['note']} note',
  );
  for (final finding in atlas.findings.take(_topFindings)) {
    out.writeln('  ${findingLine(finding)}');
  }
  if (atlas.findings.length > _topFindings) {
    out.writeln(
      '  ... ${atlas.findings.length - _topFindings} more in the report '
      '(or: flutter_atlas check --fail-on note)',
    );
  }
  return out.toString().trimRight();
}
