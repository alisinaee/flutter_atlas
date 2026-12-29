import 'dart:convert';
import 'dart:io';

import 'package:flutter_atlas/src/atlas.dart';
import 'package:flutter_atlas/src/report/html_report.dart';

/// Renders `.reference/golden/<app>.map.json` and `.code.json` into
/// `.out/<app>.html` with sample findings.
///
/// Usage: `dart run tool/render_golden.dart <app> [--root <projectRoot>]`
void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln(
      'Usage: dart run tool/render_golden.dart <app> [--root <projectRoot>]',
    );
    exitCode = 64;
    return;
  }

  final app = args.first;
  String? projectRoot;
  final rootFlag = args.indexOf('--root');
  if (rootFlag >= 0 && rootFlag + 1 < args.length) {
    projectRoot = args[rootFlag + 1];
  }

  final mapFile = File('.reference/golden/$app.map.json');
  final codeFile = File('.reference/golden/$app.code.json');
  if (!mapFile.existsSync() || !codeFile.existsSync()) {
    stderr.writeln(
      'Missing golden files for "$app" under .reference/golden/.',
    );
    exitCode = 1;
    return;
  }

  final map = jsonDecode(mapFile.readAsStringSync()) as Map<String, Object?>;
  final code = jsonDecode(codeFile.readAsStringSync()) as Map<String, Object?>;

  final repo = map['repo'] as String?;
  final repositoryUrl = _repoToHttpsUrl(repo);
  final rawDate = map['date'] as String?;
  final generatedAt =
      (rawDate != null ? DateTime.tryParse(rawDate) : null) ??
      DateTime.now().toUtc();

  final atlas = Atlas(
    meta: AtlasMeta(
      name: (map['name'] as String?) ?? app,
      package: app,
      generatedAt: generatedAt,
      toolVersion: '0.1.0-dev.1',
      commit: map['commit'] as String?,
      dirty: false,
      repositoryUrl: repositoryUrl,
    ),
    map: map,
    code: code,
    findings: _sampleFindings(code),
  );

  final html = renderHtml(atlas, projectRoot: projectRoot);
  final outFile = File('.out/$app.html')..parent.createSync(recursive: true);
  outFile.writeAsStringSync(html);
  stdout.writeln(
    'Wrote ${outFile.path} (${(html.length / 1024).toStringAsFixed(1)} KB).',
  );
}

String? _repoToHttpsUrl(String? repo) {
  if (repo == null || repo.trim().isEmpty) return null;
  final trimmed = repo.trim();
  if (trimmed.startsWith('https://')) return trimmed;
  if (trimmed.contains('://')) return null;
  return 'https://github.com/$trimmed';
}

List<Finding> _sampleFindings(Map<String, Object?> code) {
  final files = (code['files'] as List<Object?>? ?? const [])
      .cast<Map<String, Object?>>();
  String pickFile(int index) =>
      index < files.length ? files[index]['f']! as String : 'lib/main.dart';

  final first = pickFile(0);
  final second = pickFile(files.length > 1 ? 1 : 0);
  final third = pickFile(files.length > 2 ? 2 : 0);

  return [
    Finding(
      rule: 'sample-missing-guard',
      severity: Severity.bug,
      title: 'Sample bug finding for report preview',
      detail:
          'Synthetic example finding used when rendering golden snapshots '
          'with tool/render_golden.dart.',
      evidence: [Evidence(first, 1)],
      fix: 'Replace this sample finding with real health rule output.',
    ),
    Finding(
      rule: 'sample-hotspot-check',
      severity: Severity.risk,
      title: 'Sample risk finding for report preview',
      detail:
          'Synthetic example risk finding demonstrating severity and rule '
          'filters in the Health view.',
      evidence: [Evidence(second, 12), Evidence(third, 24)],
      fix: 'Add focused tests around frequently changed files.',
    ),
    Finding(
      rule: 'sample-doc-note',
      severity: Severity.note,
      title: 'Sample informational note',
      detail:
          'Synthetic example note verifying that all three severities render '
          'distinctly with evidence links.',
      evidence: [Evidence(third, 5)],
    ),
  ];
}
