/// The two MCP tools that help write a project layer. Both only read.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../atlas.dart';
import '../map/explain.dart';
import '../project/project_problem.dart';
import '../project/project_validator.dart';
import '../scan/atlas_config.dart';
import '../scan/atlas_exception.dart';
import '../scan/saved_map.dart';
import 'atlas_index.dart';
import 'safety.dart';
import 'staleness.dart';

/// The calls written on [line] of [file], explained with the adapters of the
/// project's configuration.
Map<String, Object?> explainProjectLine({
  required Atlas atlas,
  required String projectRoot,
  required String file,
  required int line,
}) {
  final path = _plainProjectFile(projectRoot, file);
  final explanation = explainLine(
    projectRoot: projectRoot,
    file: path,
    line: line,
    adapters: AtlasConfig.load(projectRoot).adapters,
    redact: redactSecrets,
  ).toJson();
  return _fit(
    sanitizeJsonValue(explanation)! as Map<String, Object?>,
    'calls',
    stale: isMapStaleForFiles(atlas, projectRoot, <String>[path]),
  );
}

/// What is wrong with the configuration, overrides and views of the project.
/// Adapter match counts are those of the scan that made [atlas].
Map<String, Object?> validateProjectLayer({
  required Atlas atlas,
  required String projectRoot,
}) {
  var config = AtlasConfig();
  final unreadable = <ProjectProblem>[];
  try {
    config = AtlasConfig.load(projectRoot);
  } on AtlasException catch (error) {
    unreadable.add(ProjectProblem.error(configFileName, error.message));
  }
  final problems = <ProjectProblem>[
    ...unreadable,
    ...validateProject(
      atlas: atlas,
      projectRoot: projectRoot,
      configWarnings: config.warnings,
      denyImports: config.denyImports,
      panel: config.panel,
    ),
  ];
  final errors = problems
      .where((problem) => problem.severity == ProblemSeverity.error)
      .length;
  return _fit(
    <String, Object?>{
      'ok': problems.isEmpty,
      'errors': errors,
      'warnings': problems.length - errors,
      'problems': <Object?>[
        for (final problem in problems)
          sanitizeJsonValue(<String, Object?>{
            ...problem.toJson(),
            'message': redactSecrets(problem.message),
          }),
      ],
    },
    'problems',
    stale:
        isMapStaleForFiles(atlas, projectRoot, const <String>[]) ||
        hasUnscannedFiles(atlas, projectRoot),
  );
}

/// [file] as a project-relative path. Unlike other tools, absolute paths and
/// every symbolic link are refused: the file is parsed, not just quoted.
String _plainProjectFile(String projectRoot, String file) {
  final path = file.replaceAll(r'\', '/').trim();
  if (p.posix.isAbsolute(path) || p.isAbsolute(path)) {
    throw UnsafePathException('Pass a project-relative path, not "$file".');
  }
  final safe = resolveSafeProjectPath(
    projectRoot: projectRoot,
    inputPath: path,
    mustExist: true,
  );
  var current = projectRoot;
  for (final segment in p.posix.split(path)) {
    current = p.join(current, segment);
    if (FileSystemEntity.isLinkSync(current)) {
      throw UnsafePathException('Symbolic links are not followed: $file');
    }
  }
  return safe.relativePath;
}

/// [body] with entries dropped from the end of its list [key] until the
/// response is within [maxResponseChars].
Map<String, Object?> _fit(
  Map<String, Object?> body,
  String key, {
  required bool stale,
}) {
  final items = List<Object?>.of(body[key]! as List<Object?>);
  final result = <String, Object?>{
    ...body,
    key: items,
    'truncated': false,
    'stale': stale,
  };
  while (items.isNotEmpty && jsonEncode(result).length > maxResponseChars) {
    items.removeLast();
    result['truncated'] = true;
  }
  return result;
}
