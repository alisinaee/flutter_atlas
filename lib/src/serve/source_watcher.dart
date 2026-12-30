import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Calls [onChange] after the project's sources or project files change and
/// then stay quiet.
///
/// Polls, because recursive file events are not available on every platform.
class SourceWatcher {
  SourceWatcher(
    this.root,
    this.onChange, {
    this.interval = const Duration(seconds: 1),
  });

  final String root;
  final Future<void> Function() onChange;

  /// Time between looks; a change is reported after one quiet interval.
  final Duration interval;

  Timer? _timer;
  String _reported = '';
  String _seen = '';
  bool _busy = false;

  void start() {
    _reported = _seen = fingerprint();
    _timer = Timer.periodic(interval, (_) => _poll());
  }

  void stop() => _timer?.cancel();

  Future<void> _poll() async {
    if (_busy) return;
    final current = fingerprint();
    final settled = current == _seen;
    _seen = current;
    if (!settled || current == _reported) return;
    _reported = current;
    _busy = true;
    try {
      await onChange();
    } finally {
      _busy = false;
    }
  }

  /// Path, size and change time of every watched file.
  String fingerprint() => _describe([
    File(p.join(root, 'flutter_atlas.yaml')),
    File(p.join(root, '.flutter_atlas', 'notes.json')),
    ..._below(root, 'flutter_atlas'),
  ], sourceFingerprint(root));
}

/// Path, size and change time of the files a scan reads: `pubspec.yaml` and
/// `lib/`.
String sourceFingerprint(String root) =>
    _describe([File(p.join(root, 'pubspec.yaml')), ..._below(root, 'lib')]);

List<File> _below(String root, String folder) {
  final path = p.join(root, folder);
  try {
    // A link is not followed: it may lead anywhere on the machine.
    if (!FileSystemEntity.isLinkSync(path) && Directory(path).existsSync()) {
      return Directory(path)
          .listSync(recursive: true, followLinks: false)
          .whereType<File>()
          .toList();
    }
  } on FileSystemException {
    // A file vanished while listing; the next look sees the settled state.
  }
  return const [];
}

String _describe(List<File> files, [String more = '']) {
  final entries = <String>[];
  for (final file in files) {
    final stat = file.statSync();
    if (stat.type == FileSystemEntityType.notFound) continue;
    entries.add(
      '${file.path} ${stat.size} ${stat.modified.microsecondsSinceEpoch}',
    );
  }
  return [...entries..sort(), more].join('\n');
}
