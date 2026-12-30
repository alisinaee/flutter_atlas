/// Findings as a SARIF 2.1.0 log, for code scanning services.
library;

import 'dart:convert';

import 'package:path/path.dart' as p;

import '../atlas.dart';
import '../diff/finding_id.dart';
import '../health/health.dart';
import '../mcp/safety.dart';
import '../mcp/staleness.dart';
import '../scan/version.dart';

const String _schema = 'https://json.schemastore.org/sarif-2.1.0.json';
const String _homepage = 'https://github.com/alisinaee/flutter_atlas';

/// Name of the entry in `partialFingerprints`.
const String sarifFingerprintKey = 'flutterAtlasFindingId/v1';

/// Builds a SARIF 2.1.0 log of [findings].
///
/// [pathPrefix] is the project's folder inside its repository (forward
/// slashes, empty at the root), so that paths are repository relative. The
/// first evidence place of a finding is its location, the others are related
/// locations. Fingerprints come from [findingIds], so they do not change when
/// code moves to other lines.
Map<String, Object?> sarifLog(
  List<Finding> findings, {
  String pathPrefix = '',
  List<Rule> rules = defaultRules,
}) {
  final summaries = {for (final rule in rules) rule.id: rule.summary};
  // A finding may come from outside the list, such as `internal-error`.
  for (final finding in findings) {
    summaries.putIfAbsent(finding.rule, () => finding.rule);
  }
  final ruleIds = summaries.keys.toList();
  final fingerprints = _fingerprints(findings);
  return {
    r'$schema': _schema,
    'version': '2.1.0',
    'runs': [
      {
        'tool': {
          'driver': {
            'name': 'flutter_atlas',
            'version': toolVersion,
            'informationUri': _homepage,
            'rules': [
              for (final id in ruleIds)
                {
                  'id': id,
                  'shortDescription': {'text': summaries[id]},
                },
            ],
          },
        },
        'results': [
          for (var i = 0; i < findings.length; i++)
            _result(
              findings[i],
              ruleIndex: ruleIds.indexOf(findings[i].rule),
              fingerprint: fingerprints[i],
              pathPrefix: pathPrefix,
            ),
        ],
      },
    ],
  };
}

Map<String, Object?> _result(
  Finding finding, {
  required int ruleIndex,
  required String fingerprint,
  required String pathPrefix,
}) {
  final fix = finding.fix;
  final message = [
    '${finding.title}: ${finding.detail}',
    if (fix != null) 'Fix: $fix',
  ].join('\n');
  final places = finding.evidence;
  return {
    'ruleId': finding.rule,
    'ruleIndex': ruleIndex,
    'level': switch (finding.severity) {
      Severity.bug => 'error',
      Severity.risk => 'warning',
      Severity.note => 'note',
    },
    'message': {'text': redactSecrets(message)},
    'locations': [_location(places.first, pathPrefix)],
    if (places.length > 1)
      'relatedLocations': [
        for (var i = 1; i < places.length; i++)
          {'id': i, ..._location(places[i], pathPrefix)},
      ],
    'partialFingerprints': {sarifFingerprintKey: fingerprint},
  };
}

Map<String, Object?> _location(Evidence place, String pathPrefix) => {
  'physicalLocation': {
    'artifactLocation': {
      'uri': _uri(p.posix.join(pathPrefix, place.file)),
      'uriBaseId': '%SRCROOT%',
    },
    'region': {'startLine': place.line},
  },
};

String _uri(String path) =>
    p.posix.split(path).map(Uri.encodeComponent).join('/');

/// One fingerprint per finding: a hash of its identities, which hides any
/// project text in them. Findings with the same identities get a counter.
List<String> _fingerprints(List<Finding> findings) {
  final seen = <String, int>{};
  return [
    for (final finding in findings)
      () {
        final ids = findingIds(finding).keys.toList()..sort();
        final hash = sha256Hex(utf8.encode(ids.join('\n')));
        final count = seen.update(hash, (n) => n + 1, ifAbsent: () => 1);
        return count == 1 ? hash : '$hash:$count';
      }(),
  ];
}
