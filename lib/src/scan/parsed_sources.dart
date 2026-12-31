/// The hand-written Dart files of a project, read and parsed once per scan.
library;

import 'dart:io';

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:path/path.dart' as p;

import '../atlas.dart' show UnreadFile;

final RegExp _generated = RegExp(r'\.(g|freezed)\.dart$');

/// Whether the scan reads the Dart file at [relativePath], relative to the
/// project root with forward slashes.
bool isScannedSource(String relativePath) =>
    relativePath.endsWith('.dart') &&
    !_generated.hasMatch(relativePath) &&
    !relativePath.startsWith('lib/l10n/');

/// One scanned file: its parse result, or why it could not be read.
class ParsedFile {
  const ParsedFile._(this.path, {this.result, this.readError});

  /// Project-relative path with `/` separators.
  final String path;

  /// Content, syntax tree, line table and diagnostics; null when unreadable.
  final ParseStringResult? result;

  /// Why the file could not be read (such as invalid UTF-8), else null.
  final String? readError;
}

/// An immutable snapshot of the non-generated Dart files under `lib/`.
///
/// The syntax trees are shared by every stage, so no stage may change them.
/// Hold it only for the length of one scan: it keeps every tree alive.
class ParsedSources {
  ParsedSources._(this._files);

  /// Reads and parses `<projectRoot>/lib`. Links are not followed, and a `lib/`
  /// that leads outside the project is not read at all.
  factory ParsedSources.load(String projectRoot) {
    final root = p.normalize(Directory(projectRoot).absolute.path);
    final lib = Directory(p.join(root, 'lib'));
    // Links may lead anywhere on the machine.
    if (!lib.existsSync() ||
        !p.isWithin(
          Directory(root).resolveSymbolicLinksSync(),
          lib.resolveSymbolicLinksSync(),
        )) {
      return ParsedSources._(const {});
    }
    final files =
        lib
            .listSync(recursive: true, followLinks: false)
            .whereType<File>()
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));

    final parsed = <String, ParsedFile>{};
    for (final file in files) {
      final path = p.posix.joinAll(p.split(p.relative(file.path, from: root)));
      if (isScannedSource(path)) parsed[path] = _parse(file, path);
    }
    return ParsedSources._(parsed);
  }

  final Map<String, ParsedFile> _files;

  /// Every scanned file, ordered by path.
  Iterable<ParsedFile> get files => _files.values;

  /// The file at the project-relative [path], or null when it is not scanned.
  ParsedFile? operator [](String path) => _files[path];

  /// The text of [path], or null when it is not scanned or was unreadable.
  String? content(String path) => _files[path]?.result?.content;

  /// The files that were not read in full, with the place of the first error.
  List<UnreadFile> get unread => [for (final file in files) ?_unread(file)];

  static UnreadFile? _unread(ParsedFile file) {
    final result = file.result;
    if (result == null) {
      return UnreadFile(file.path, 1, 'The file could not be read as text.');
    }
    if (result.errors.isEmpty) return null;
    final first = result.errors.reduce((a, b) => b.offset < a.offset ? b : a);
    return UnreadFile(
      file.path,
      result.lineInfo.getLocation(first.offset).lineNumber,
      'Syntax error, so facts may be missing: ${first.message}',
    );
  }

  static ParsedFile _parse(File file, String path) {
    final String content;
    try {
      content = file.readAsStringSync();
    } on Object catch (error) {
      return ParsedFile._(path, readError: error.toString());
    }
    return ParsedFile._(
      path,
      result: parseString(
        content: content,
        throwIfDiagnostics: false,
        featureSet: FeatureSet.latestLanguageVersion(),
      ),
    );
  }
}
