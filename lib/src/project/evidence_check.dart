/// Checks that evidence still points at the source it names.
library;

import 'dart:convert';
import 'dart:io';

import '../mcp/safety.dart';
import 'json_fields.dart';

/// Source files larger than this are not read.
const int _maxSourceBytes = 4 * 1024 * 1024;

/// A claim about one line of the scanned project.
class EvidenceRef {
  const EvidenceRef(this.file, this.line, [this.text]);

  /// Reads `{file, line, text?}`.
  factory EvidenceRef.fromFields(JsonFields fields) => EvidenceRef(
    fields.string('file'),
    fields.integer('line'),
    fields.optionalString('text'),
  );

  /// The keys of an evidence object.
  static const Set<String> keys = {'file', 'line', 'text'};

  final String file;
  final int line;

  /// What the line says, compared without surrounding space.
  final String? text;
}

/// What became of an [EvidenceRef].
enum EvidenceState {
  /// The line says what was claimed.
  valid,

  /// The text is now on another line, and only there.
  moved,

  /// The text is gone, ambiguous, or the line or file does not exist.
  stale,

  /// The path or line number is not allowed.
  invalid,
}

/// The result of checking one [EvidenceRef].
class EvidenceCheck {
  const EvidenceCheck(this.state, this.line, [this.message]);

  final EvidenceState state;

  /// The line to use: the new one when [state] is [EvidenceState.moved].
  final int line;

  /// Why the evidence is not plainly valid, or what it lacks.
  final String? message;

  /// Whether the fact may be used.
  bool get holds =>
      state == EvidenceState.valid || state == EvidenceState.moved;
}

/// Checks evidence against the files below one project root.
class EvidenceChecker {
  EvidenceChecker(this.projectRoot);

  final String projectRoot;
  final Map<String, List<String>?> _lines = {};

  EvidenceCheck check(EvidenceRef ref) {
    final refused = _refusal(ref);
    if (refused != null) {
      return EvidenceCheck(EvidenceState.invalid, ref.line, refused);
    }
    final List<String>? lines;
    try {
      lines = _read(ref.file);
    } on UnsafePathException catch (error) {
      return EvidenceCheck(EvidenceState.invalid, ref.line, error.message);
    }
    if (lines == null) {
      return EvidenceCheck(
        EvidenceState.stale,
        ref.line,
        '${ref.file} cannot be read',
      );
    }
    return _compare(ref, lines);
  }

  String? _refusal(EvidenceRef ref) {
    if (ref.line < 1) return 'line must be 1 or more';
    final file = ref.file;
    if (file.contains(r'\')) return 'use forward slashes in "$file"';
    if (file.startsWith('/') || RegExp('^[A-Za-z]:').hasMatch(file)) {
      return '"$file" must be relative to the project root';
    }
    return null;
  }

  /// The lines of [file], or null when there is no readable file there.
  List<String>? _read(String file) => _lines.putIfAbsent(file, () {
    try {
      final safe = resolveSafeProjectPath(
        projectRoot: projectRoot,
        inputPath: file,
      );
      final source = File(safe.absolutePath);
      final stat = source.statSync();
      if (stat.type != FileSystemEntityType.file ||
          stat.size > _maxSourceBytes) {
        return null;
      }
      return const LineSplitter().convert(
        utf8.decode(source.readAsBytesSync(), allowMalformed: true),
      );
    } on FileSystemException {
      return null;
    }
  });

  EvidenceCheck _compare(EvidenceRef ref, List<String> lines) {
    final inRange = ref.line <= lines.length;
    final expected = ref.text?.trim() ?? '';
    if (expected.isEmpty) {
      return inRange
          ? EvidenceCheck(
              EvidenceState.valid,
              ref.line,
              'evidence has no "text", so a change of the line goes unnoticed',
            )
          : EvidenceCheck(
              EvidenceState.stale,
              ref.line,
              '${ref.file} has no line ${ref.line}',
            );
    }
    if (inRange && lines[ref.line - 1].trim() == expected) {
      return EvidenceCheck(EvidenceState.valid, ref.line);
    }
    final found = [
      for (var i = 0; i < lines.length; i++)
        if (lines[i].trim() == expected) i + 1,
    ];
    if (found.length == 1) {
      return EvidenceCheck(
        EvidenceState.moved,
        found.single,
        'the text of ${ref.file}:${ref.line} is now on line ${found.single}',
      );
    }
    return EvidenceCheck(
      EvidenceState.stale,
      ref.line,
      found.isEmpty
          ? 'the text is no longer in ${ref.file}'
          : 'the text is on ${found.length} lines of ${ref.file}, '
                'none of them line ${ref.line}',
    );
  }
}
