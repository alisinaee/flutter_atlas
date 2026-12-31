/// Git commit and per-file change history for the past year.
library;

import 'dart:convert';
import 'dart:io';

/// Commit count and per-file churn in the past year.
class GitHistory {
  /// Creates a [GitHistory] snapshot.
  const GitHistory({required this.commitCount, required this.fileChanges});

  /// Total commits in the repository during the last year.
  final int commitCount;

  /// Number of commits touching each `lib/...` file during the last year.
  final Map<String, int> fileChanges;
}

/// Formats a [DateTime] as `YYYY-MM-DD`.
String formatIsoDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

/// Reads git history for [projectRoot] over the past year.
///
/// Returns `null` when `git` is missing, [projectRoot] is not a git repository,
/// or git fails (e.g., an empty repo with no commits). Runs `git` directly
/// without a shell, disabling hooks, pagers, fsmonitor, and optional locks.
GitHistory? readGitHistory(String projectRoot, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final since = formatIsoDate(
    DateTime(reference.year - 1, reference.month, reference.day),
  );
  final baseArgs = <String>[
    '-C',
    projectRoot,
    '-c',
    'core.fsmonitor=false',
    '-c',
    'core.hooksPath=/dev/null',
    '-c',
    'log.showSignature=false',
    '-c',
    // Else a name such as `é.dart` comes back quoted and escaped.
    'core.quotePath=false',
    '--no-pager',
  ];
  const env = <String, String>{'GIT_OPTIONAL_LOCKS': '0'};

  final filesResult = _runGit([
    ...baseArgs,
    'log',
    '--format=',
    '--name-only',
    // Paths from the project, which may be a folder of a larger repository.
    '--relative',
    '--since=$since',
    '--',
    'lib',
  ], env);
  if (filesResult == null) {
    return null;
  }

  final commitsResult = _runGit([
    ...baseArgs,
    'log',
    '--since=$since',
    '--format=%h',
  ], env);
  if (commitsResult == null) {
    return null;
  }

  final fileChanges = <String, int>{};
  for (final rawLine in filesResult.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) {
      continue;
    }
    fileChanges[line] = (fileChanges[line] ?? 0) + 1;
  }

  final commitCount = commitsResult
      .split(RegExp(r'\s+'))
      .where((token) => token.isNotEmpty)
      .length;

  return GitHistory(commitCount: commitCount, fileChanges: fileChanges);
}

String? _runGit(List<String> args, Map<String, String> environment) {
  try {
    final result = Process.runSync(
      'git',
      args,
      runInShell: false,
      environment: environment,
      stdoutEncoding: const Utf8Codec(allowMalformed: true),
    );
    if (result.exitCode != 0) {
      return null;
    }
    return result.stdout as String;
  } on ProcessException {
    return null;
  }
}
