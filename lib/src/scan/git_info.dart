import 'dart:io';

import '../report/html_report.dart' show sanitizeRepositoryUrl;

/// What git knows about the scanned folder.
class GitInfo {
  const GitInfo({this.commit, this.dirty = false, this.repositoryUrl});

  final String? commit;
  final bool dirty;

  /// HTTPS address of the `origin` remote, without credentials.
  final String? repositoryUrl;
}

/// Reads commit, state and remote of [root] without running repository code.
///
/// Returns an empty [GitInfo] when git is missing or [root] is not in a
/// repository.
GitInfo readGitInfo(String root) {
  final commit = _git(root, const ['rev-parse', 'HEAD']);
  if (commit == null) return const GitInfo();
  final status = _git(root, [
    // A repository's own config may define filter programs that `status`
    // would run, so they are switched off first.
    ..._filterOverrides(root),
    'status',
    '--porcelain',
    '--ignore-submodules=all',
    '--',
    '.',
    ':(exclude).flutter_atlas',
  ]);
  return GitInfo(
    commit: commit,
    dirty: status != null && status.isNotEmpty,
    repositoryUrl: normalizeRemoteUrl(
      _git(root, const ['config', '--get', 'remote.origin.url']),
    ),
  );
}

/// Turns a git remote address into an HTTPS URL, or null when it has no web
/// form (such as a local path). Credentials are removed.
String? normalizeRemoteUrl(String? raw) {
  final remote = raw?.trim() ?? '';
  if (remote.isEmpty) return null;

  // The scp form: `user@host:owner/repo.git`.
  final scp = RegExp(
    r'^(?:[^@/]+@)?([^/:]{2,}):(?!//)(.+)$',
  ).firstMatch(remote);
  if (scp != null) {
    final path = scp.group(2)!.replaceFirst(RegExp(r'^/'), '');
    return sanitizeRepositoryUrl('https://${scp.group(1)}/$path');
  }

  final uri = Uri.tryParse(remote);
  if (uri == null || uri.host.isEmpty) return null;
  if (!const {'https', 'http', 'ssh', 'git'}.contains(uri.scheme)) return null;
  final keepPort = uri.scheme == 'https' && uri.hasPort;
  return sanitizeRepositoryUrl(
    Uri(
      scheme: 'https',
      host: uri.host,
      port: keepPort ? uri.port : null,
      path: uri.path,
    ).toString(),
  );
}

List<String> _filterOverrides(String root) {
  final keys = _git(root, const [
    'config',
    '--local',
    '--includes',
    '--name-only',
    '--get-regexp',
    r'^filter\.',
  ]);
  if (keys == null) return const [];
  final filters = {
    for (final key in keys.split('\n'))
      if (key.lastIndexOf('.') > 'filter.'.length)
        key.substring(0, key.lastIndexOf('.')),
  };
  return [
    for (final filter in filters) ...[
      for (final setting in const ['clean=', 'smudge=', 'process=']) ...[
        '-c',
        '$filter.$setting',
      ],
      '-c',
      '$filter.required=false',
    ],
  ];
}

String? _git(String root, List<String> args) {
  try {
    final result = Process.runSync(
      'git',
      [
        '-C',
        root,
        '-c',
        'core.fsmonitor=false',
        '-c',
        'core.hooksPath=/dev/null',
        '--no-pager',
        ...args,
      ],
      environment: const {'GIT_OPTIONAL_LOCKS': '0'},
    );
    if (result.exitCode != 0) return null;
    return (result.stdout as String).trim();
  } on ProcessException {
    return null;
  }
}
