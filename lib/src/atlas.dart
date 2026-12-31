import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Version of the JSON file written by [Atlas.save].
const int atlasSchemaVersion = 1;

/// How serious a [Finding] is.
enum Severity {
  /// Code that very likely fails or does nothing at run time.
  bug,

  /// Something that can cause trouble and deserves a check.
  risk,

  /// Useful to know, no action implied.
  note,
}

/// A place in the scanned project. [file] is relative to the project root and
/// uses forward slashes; [line] starts at 1.
class Evidence {
  const Evidence(this.file, this.line);

  factory Evidence.fromJson(Map<String, Object?> json) =>
      Evidence(json['file']! as String, json['line']! as int);

  final String file;
  final int line;

  Map<String, Object?> toJson() => {'file': file, 'line': line};
}

/// One result of a health rule.
class Finding {
  const Finding({
    required this.rule,
    required this.severity,
    required this.title,
    required this.detail,
    required this.evidence,
    this.fix,
  });

  factory Finding.fromJson(Map<String, Object?> json) => Finding(
    rule: json['rule']! as String,
    severity: Severity.values.byName(json['severity']! as String),
    title: json['title']! as String,
    detail: json['detail']! as String,
    evidence: [
      for (final item in json['evidence']! as List<Object?>)
        Evidence.fromJson(item! as Map<String, Object?>),
    ],
    fix: json['fix'] as String?,
  );

  /// Stable id such as `route-missing-argument`.
  final String rule;
  final Severity severity;
  final String title;
  final String detail;

  /// Never empty: a finding without evidence must not be reported.
  final List<Evidence> evidence;

  /// What to do about it, in one sentence.
  final String? fix;

  Map<String, Object?> toJson() => {
    'rule': rule,
    'severity': severity.name,
    'title': title,
    'detail': detail,
    'evidence': [for (final item in evidence) item.toJson()],
    if (fix != null) 'fix': fix,
  };
}

/// A source file the scan could not read in full, so facts may be missing.
class UnreadFile {
  const UnreadFile(this.file, this.line, this.reason);

  factory UnreadFile.fromJson(Map<String, Object?> json) => UnreadFile(
    json['file']! as String,
    json['line']! as int,
    json['reason']! as String,
  );

  /// Path relative to the project root, with forward slashes.
  final String file;

  /// Line of the first error; 1 when the file could not be read at all.
  final int line;
  final String reason;

  Map<String, Object?> toJson() => {
    'file': file,
    'line': line,
    'reason': reason,
  };
}

/// Facts about the scan itself.
class AtlasMeta {
  const AtlasMeta({
    required this.name,
    required this.package,
    required this.generatedAt,
    required this.toolVersion,
    this.commit,
    this.dirty = false,
    this.repositoryUrl,
    this.fileHashes = const {},
    this.unreadFiles = const [],
  });

  factory AtlasMeta.fromJson(Map<String, Object?> json) => AtlasMeta(
    name: json['name']! as String,
    package: json['package']! as String,
    generatedAt: DateTime.parse(json['generatedAt']! as String),
    toolVersion: json['toolVersion']! as String,
    commit: json['commit'] as String?,
    dirty: json['dirty'] as bool? ?? false,
    repositoryUrl: json['repositoryUrl'] as String?,
    fileHashes: (json['fileHashes'] as Map<String, Object?>? ?? const {})
        .cast(),
    unreadFiles: [
      for (final item in json['unreadFiles'] as List<Object?>? ?? const [])
        UnreadFile.fromJson(item! as Map<String, Object?>),
    ],
  );

  final String name;
  final String package;
  final DateTime generatedAt;
  final String toolVersion;

  /// Full git commit id, or null outside a git repository.
  final String? commit;

  /// Whether the working tree had uncommitted changes.
  final bool dirty;
  final String? repositoryUrl;

  /// Content hash per scanned file, used to tell when the map is out of date.
  final Map<String, String> fileHashes;

  /// Files that were not read in full; the `files` coverage counts them.
  final List<UnreadFile> unreadFiles;

  Map<String, Object?> toJson() => {
    'name': name,
    'package': package,
    'generatedAt': generatedAt.toUtc().toIso8601String(),
    'toolVersion': toolVersion,
    if (commit != null) 'commit': commit,
    'dirty': dirty,
    if (repositoryUrl != null) 'repositoryUrl': repositoryUrl,
    'fileHashes': fileHashes,
    if (unreadFiles.isNotEmpty)
      'unreadFiles': [for (final file in unreadFiles) file.toJson()],
  };
}

/// The complete result of one scan.
///
/// [map] and [code] use the compact schemas described in `doc/schema.md`.
class Atlas {
  const Atlas({
    required this.meta,
    required this.map,
    required this.code,
    required this.findings,
  });

  factory Atlas.fromJson(Map<String, Object?> json) {
    if (json['schema'] != atlasSchemaVersion) {
      throw FormatException(
        'This map uses format ${json['schema']}, but this version of '
        'flutter_atlas reads format $atlasSchemaVersion. Scan again.',
      );
    }
    return Atlas(
      meta: AtlasMeta.fromJson(json['meta']! as Map<String, Object?>),
      map: json['map']! as Map<String, Object?>,
      code: json['code']! as Map<String, Object?>,
      findings: [
        for (final item in json['findings']! as List<Object?>)
          Finding.fromJson(item! as Map<String, Object?>),
      ],
    );
  }

  /// Reads a map written by [save].
  factory Atlas.load(String path) => Atlas.fromJson(
    jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>,
  );

  final AtlasMeta meta;
  final Map<String, Object?> map;
  final Map<String, Object?> code;
  final List<Finding> findings;

  /// Where a project's map is kept, relative to the project root.
  static String defaultPath(String projectRoot) =>
      p.join(projectRoot, '.flutter_atlas', 'atlas.json');

  Map<String, Object?> toJson() => {
    'schema': atlasSchemaVersion,
    'meta': meta.toJson(),
    'map': map,
    'code': code,
    'findings': [for (final item in findings) item.toJson()],
  };

  void save(String path) {
    final file = File(path)..parent.createSync(recursive: true);
    // Write beside the target and rename, so a reader never sees half a file.
    final partial = File('$path.tmp')..writeAsStringSync(jsonEncode(toJson()));
    partial.renameSync(file.path);
  }
}
