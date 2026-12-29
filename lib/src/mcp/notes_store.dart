import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import 'safety.dart';

/// Maximum number of notes retained in `.flutter_atlas/notes.json`.
const int maxNotesCount = 200;

/// Maximum length of a single note's text.
const int maxNoteTextLength = 1000;

/// Maximum length of auxiliary note fields (`targetKind`, `targetId`).
const int maxNoteFieldLength = 200;

/// Maximum serialized byte size for `.flutter_atlas/notes.json`.
const int maxNotesFileBytes = 256 * 1024;

/// A persisted developer/agent note stored separately from scanned map facts.
class AtlasNote {
  const AtlasNote({
    required this.id,
    required this.text,
    required this.createdAt,
    this.targetKind,
    this.targetId,
    this.file,
    this.line,
  });

  factory AtlasNote.fromJson(Map<String, Object?> json) {
    return AtlasNote(
      id: sanitizeText(json['id']?.toString() ?? '', maxLength: 64),
      text: sanitizeText(
        json['text']?.toString() ?? '',
        maxLength: maxNoteTextLength,
      ),
      createdAt: sanitizeText(
        json['createdAt']?.toString() ?? '',
        maxLength: 64,
      ),
      targetKind: json['targetKind'] == null
          ? null
          : sanitizeText(
              json['targetKind'].toString(),
              maxLength: maxNoteFieldLength,
            ),
      targetId: json['targetId'] == null
          ? null
          : sanitizeText(
              json['targetId'].toString(),
              maxLength: maxNoteFieldLength,
            ),
      file: json['file'] == null
          ? null
          : sanitizeText(
              json['file'].toString(),
              maxLength: maxNoteFieldLength,
            ),
      line: json['line'] is int ? json['line'] as int : null,
    );
  }

  final String id;
  final String text;
  final String createdAt;
  final String? targetKind;
  final String? targetId;
  final String? file;
  final int? line;

  /// Notes are always inferred and never verified facts.
  String get kind => 'inferred';
  bool get verified => false;

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'kind': kind,
        'verified': verified,
        'text': text,
        'createdAt': createdAt,
        if (targetKind != null) 'targetKind': targetKind,
        if (targetId != null) 'targetId': targetId,
        if (file != null) 'file': file,
        if (line != null) 'line': line,
      };
}

/// Manages `.flutter_atlas/notes.json` inside a project root.
class NotesStore {
  NotesStore(this.projectRoot);

  final String projectRoot;

  /// Path to `.flutter_atlas/notes.json` inside [projectRoot].
  String get notesFilePath =>
      p.join(projectRoot, '.flutter_atlas', 'notes.json');

  /// Reads all stored notes, returning an empty list if none exist.
  List<AtlasNote> readAll() {
    final file = File(notesFilePath);
    if (!file.existsSync()) {
      return const <AtlasNote>[];
    }
    final content = file.readAsStringSync();
    if (content.trim().isEmpty) {
      return const <AtlasNote>[];
    }
    final decoded = jsonDecode(content);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Invalid notes.json structure.');
    }
    final rawNotes = decoded['notes'];
    if (rawNotes is! List) {
      return const <AtlasNote>[];
    }
    return <AtlasNote>[
      for (final item in rawNotes)
        if (item is Map) AtlasNote.fromJson(item.cast<String, Object?>()),
    ];
  }

  /// Appends a new note after sanitizing fields and enforcing size limits.
  AtlasNote addNote({
    required String text,
    String? targetKind,
    String? targetId,
    String? file,
    int? line,
  }) {
    final cleanedText = sanitizeText(text, maxLength: maxNoteTextLength).trim();
    if (cleanedText.isEmpty) {
      throw ArgumentError.value(text, 'text', 'Note text must not be empty.');
    }

    String? safeFile;
    if (file != null && file.trim().isNotEmpty) {
      safeFile = resolveSafeProjectPath(
        projectRoot: projectRoot,
        inputPath: file.trim(),
      ).relativePath;
    }

    if (line != null && line < 1) {
      throw ArgumentError.value(line, 'line', 'Line must be >= 1.');
    }

    final existing = readAll();
    if (existing.length >= maxNotesCount) {
      throw StateError(
        'Notes limit reached ($maxNotesCount). Cannot add more notes.',
      );
    }

    final now = DateTime.now().toUtc();
    final note = AtlasNote(
      id: 'note-${now.microsecondsSinceEpoch}-${existing.length + 1}',
      text: cleanedText,
      createdAt: now.toIso8601String(),
      targetKind: _cleanOptional(targetKind),
      targetId: _cleanOptional(targetId),
      file: safeFile,
      line: line,
    );

    final updated = <AtlasNote>[...existing, note];
    final payload = jsonEncode(<String, Object?>{
      'schema': 1,
      'notes': [for (final item in updated) item.toJson()],
    });
    if (utf8.encode(payload).length > maxNotesFileBytes) {
      throw StateError(
        'Notes storage would exceed the $maxNotesFileBytes byte limit.',
      );
    }

    final targetFile = File(notesFilePath)..parent.createSync(recursive: true);
    final partial = File('${targetFile.path}.tmp')..writeAsStringSync(payload);
    partial.renameSync(targetFile.path);
    return note;
  }

  String? _cleanOptional(String? value) {
    if (value == null) return null;
    final cleaned = sanitizeText(value, maxLength: maxNoteFieldLength).trim();
    return cleaned.isEmpty ? null : cleaned;
  }
}
