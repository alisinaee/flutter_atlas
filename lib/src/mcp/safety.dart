import 'dart:io';

import 'package:path/path.dart' as p;

/// Maximum length for untrusted project strings returned in JSON fields.
const int maxUntrustedStringLength = 500;

/// Maximum length for a single source line returned by `get_evidence`.
const int maxEvidenceLineLength = 400;

final RegExp _bidiCharsRegex = RegExp(
  r'[\u061C\u200E\u200F\u202A-\u202E\u2066-\u2069]',
);
final RegExp _controlCharsRegex = RegExp(r'[\u0000-\u001F\u007F-\u009F]');
final RegExp _whitespaceCollapseRegex = RegExp(r'[\r\n\t]+');

final List<(RegExp, String)> _secretPatterns = <(RegExp, String)>[
  (
    RegExp(
      r'-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----[\s\S]*?-----END [A-Z0-9 ]*PRIVATE KEY-----',
    ),
    '[REDACTED PRIVATE KEY]',
  ),
  (
    RegExp(r'-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----.*'),
    '[REDACTED PRIVATE KEY]',
  ),
  (RegExp(r'\b(Bearer|Basic)[ \t]+[A-Za-z0-9\-._~+/]+=*'), r'$1 [REDACTED]'),
  (
    RegExp(r'\beyJ[A-Za-z0-9_-]{8,}\.eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}'),
    '[REDACTED_JWT]',
  ),
  (RegExp(r'\b(gh[pousr]_[A-Za-z0-9_]{16,})\b'), '[REDACTED_TOKEN]'),
  (
    RegExp(r'\b((?:sk|pk|rk)_(?:live|test)_[A-Za-z0-9]{12,})\b'),
    '[REDACTED_KEY]',
  ),
  (RegExp(r'\b(sk-[A-Za-z0-9_-]{16,})\b'), '[REDACTED_KEY]'),
  (RegExp(r'\b(AIza[0-9A-Za-z\-_]{30,})\b'), '[REDACTED_KEY]'),
  (RegExp(r'\b(AKIA[0-9A-Z]{16})\b'), '[REDACTED_KEY]'),
  (RegExp(r'\b(xox[baprs]-[0-9A-Za-z\-]{10,})\b'), '[REDACTED_TOKEN]'),
  (RegExp(r'\b(ya29\.[0-9A-Za-z\-_]{16,})\b'), '[REDACTED_TOKEN]'),
  (RegExp(r'(https?://)([^:\s/@]+):([^@\s/]+)@'), r'$1[REDACTED]@'),
];

/// A quoted value given to a name that says it is a secret: `_apiKey = '...'`,
/// `{'api_key': '...'}`, `map['apiKey'] = '...'` or `get apiKey => '...'`.
///
/// Anything may come before the secret word, so prefixes such as `_`, `k` and
/// `stripe` match. Group 1 is all before the value; group 2 is the value: one
/// string of any kind, or several written after each other.
final RegExp _namedSecret = RegExp(
  r'''((?:api[_-]?key|api[_-]?secret|access[_-]?token|auth[_-]?token|refresh[_-]?token|bearer[_-]?token|secret[_-]?key|private[_-]?key|client[_-]?secret|signing[_-]?key|encryption[_-]?key|password|passwd|pwd)'''
  r'''(?:_?(?:prod|production|dev|development|staging|stage|test|live|debug|release|android|ios|web|v?\d+))?['"]?\]?\s*(?:\?\?=|=>|==?|:)\s*)'''
  '($_stringLiteral(?:\\s*$_stringLiteral)*)',
  caseSensitive: false,
);

const String _stringLiteral =
    r"(?:r?(?:'''[\s\S]+?'''|"
    r'"""[\s\S]+?"""|'
    r"'(?:\\.|[^'\\\r\n])+'|"
    r'"(?:\\.|[^"\\\r\n])+"))';

/// Shorter values, quotes included, are not worth hiding.
const int _minSecretLiteral = 6;

/// A route or endpoint, such as the value of `resetPassword`.
final RegExp _lowerCasePath = RegExp(r'''^r?(['"])/[a-z][a-z0-9/_:.{}-]*\1$''');

const Set<String> _blockedExtensions = <String>{
  '.jks',
  '.keystore',
  '.bks',
  '.p12',
  '.pfx',
  '.pem',
  '.key',
  '.der',
  '.crt',
  '.cer',
  '.p8',
  '.mobileprovision',
  '.ppk',
  '.kdbx',
  '.asc',
  '.gpg',
  '.rsa',
  '.dsa',
  '.ecdsa',
  '.ed25519',
};

const Set<String> _blockedBasenames = <String>{
  'key.properties',
  'keystore.properties',
  'google-services.json',
  'googleservice-info.plist',
  'service-account.json',
  'secrets.json',
  'secrets.yaml',
  'secrets.yml',
  'credentials.json',
  'id_rsa',
  'id_ed25519',
  'id_ecdsa',
  'id_dsa',
};

/// Exception thrown when a path argument fails security validation.
class UnsafePathException implements Exception {
  const UnsafePathException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Validated project path information.
class SafeProjectPath {
  const SafeProjectPath({
    required this.relativePath,
    required this.absolutePath,
  });

  /// Project-relative path using forward slashes.
  final String relativePath;

  /// Resolved absolute filesystem path inside the project root.
  final String absolutePath;
}

/// Sanitizes untrusted project text by removing bidirectional-override and
/// control characters, optionally collapsing newlines/tabs, and cutting overly
/// long strings.
String sanitizeText(
  String input, {
  int maxLength = maxUntrustedStringLength,
  bool singleLine = true,
}) {
  var cleaned = input.replaceAll(_bidiCharsRegex, '');
  if (singleLine) {
    cleaned = cleaned.replaceAll(_whitespaceCollapseRegex, ' ');
  } else {
    cleaned = cleaned.replaceAll('\t', '  ');
  }
  cleaned = cleaned.replaceAll(_controlCharsRegex, '');
  if (maxLength > 3 && cleaned.length > maxLength) {
    cleaned = '${cleaned.substring(0, maxLength - 3)}...';
  } else if (cleaned.length > maxLength) {
    cleaned = cleaned.substring(0, maxLength);
  }
  return cleaned;
}

/// Recursively sanitizes all strings inside a JSON-compatible value.
Object? sanitizeJsonValue(
  Object? value, {
  int maxStringLength = maxUntrustedStringLength,
}) {
  if (value is String) {
    return sanitizeText(value, maxLength: maxStringLength);
  }
  if (value is List) {
    return [
      for (final item in value)
        sanitizeJsonValue(item, maxStringLength: maxStringLength),
    ];
  }
  if (value is Map) {
    return <String, Object?>{
      for (final entry in value.entries)
        sanitizeText(entry.key.toString(), maxLength: 120): sanitizeJsonValue(
          entry.value,
          maxStringLength: maxStringLength,
        ),
    };
  }
  return value;
}

/// Redacts substrings that look like keys, tokens, or passwords in code
/// evidence.
String redactSecrets(String text) {
  var redacted = text;
  for (final (pattern, replacement) in _secretPatterns) {
    redacted = _replace(redacted, pattern, (match) {
      return replacement.contains(r'$1')
          ? replacement.replaceAll(r'$1', match.group(1) ?? '')
          : replacement;
    });
  }
  return _replace(redacted, _namedSecret, (match) {
    final value = match.group(2)!;
    return value.length < _minSecretLiteral || _lowerCasePath.hasMatch(value)
        ? match.group(0)!
        : "${match.group(1)}'[REDACTED]'";
  });
}

/// [lines] of one file with secrets redacted, as many lines as before.
///
/// Reads them together, because a key block spans lines and the formatter puts
/// a long value on the line after its name.
List<String> redactSecretLines(List<String> lines) =>
    lines.isEmpty ? const [] : redactSecrets(lines.join('\n')).split('\n');

/// Replaces every match, adding back the line breaks the replacement lost so
/// that line numbers stay right.
String _replace(
  String text,
  RegExp pattern,
  String Function(Match match) replacement,
) => text.replaceAllMapped(pattern, (match) {
  final result = replacement(match);
  final lost = _lineBreaks(match.group(0)!) - _lineBreaks(result);
  return lost > 0 ? result + '\n' * lost : result;
});

int _lineBreaks(String text) => '\n'.allMatches(text).length;

/// Validates and resolves [inputPath] inside [projectRoot].
///
/// Rejects path traversal (`..`), paths outside [projectRoot], symlinks that
/// resolve outside [projectRoot], dotfiles, `.env` files, keystores, and key
/// files.
SafeProjectPath resolveSafeProjectPath({
  required String projectRoot,
  required String inputPath,
  bool mustExist = false,
}) {
  if (inputPath.isEmpty || inputPath.contains('\x00')) {
    throw const UnsafePathException('Path must be a non-empty valid path.');
  }

  final normalizedInput = inputPath.replaceAll('\\', '/').trim();
  if (normalizedInput.isEmpty) {
    throw const UnsafePathException('Path must not be blank.');
  }

  final rootDir = Directory(projectRoot);
  final resolvedRoot = rootDir.existsSync()
      ? rootDir.resolveSymbolicLinksSync()
      : p.normalize(p.absolute(projectRoot));

  final String candidateAbs;
  if (p.isAbsolute(inputPath)) {
    candidateAbs = p.normalize(inputPath);
    if (!p.isWithin(resolvedRoot, candidateAbs)) {
      throw UnsafePathException('Path escapes project root: $inputPath');
    }
    final relFromRoot = p
        .relative(candidateAbs, from: resolvedRoot)
        .replaceAll(p.separator, '/');
    for (final seg in relFromRoot.split('/').where((s) => s.isNotEmpty)) {
      if (seg == '.' || seg == '..') {
        throw UnsafePathException(
          'Path traversal or relative dot segments are not allowed: $inputPath',
        );
      }
      _assertSafeSegment(seg, inputPath);
    }
  } else {
    // Reject raw `..` segments or dotfile segments before any normalization
    // can hide them.
    final rawSegments = normalizedInput.split('/').where((s) => s.isNotEmpty);
    for (final seg in rawSegments) {
      if (seg == '.' || seg == '..') {
        throw UnsafePathException(
          'Path traversal or relative dot segments are not allowed: $inputPath',
        );
      }
      _assertSafeSegment(seg, inputPath);
    }
    candidateAbs = p.normalize(p.join(resolvedRoot, normalizedInput));
    if (!p.isWithin(resolvedRoot, candidateAbs)) {
      throw UnsafePathException('Path escapes project root: $inputPath');
    }
  }

  final resolvedAbs = _resolveExistingOrAncestorSymlinks(
    candidateAbs: candidateAbs,
    resolvedRoot: resolvedRoot,
    mustExist: mustExist,
    rawInput: inputPath,
  );

  if (!p.isWithin(resolvedRoot, resolvedAbs)) {
    throw UnsafePathException('Resolved path escapes project root: $inputPath');
  }

  final relFromResolved = p
      .relative(resolvedAbs, from: resolvedRoot)
      .replaceAll(p.separator, '/');
  final resolvedSegments = relFromResolved
      .split('/')
      .where((s) => s.isNotEmpty)
      .toList();
  if (resolvedSegments.isEmpty) {
    throw UnsafePathException('Path must point to a file inside project root.');
  }
  for (final seg in resolvedSegments) {
    _assertSafeSegment(seg, inputPath);
  }
  _assertNotSensitiveFile(resolvedSegments.last, inputPath);

  return SafeProjectPath(
    relativePath: relFromResolved,
    absolutePath: resolvedAbs,
  );
}

String _resolveExistingOrAncestorSymlinks({
  required String candidateAbs,
  required String resolvedRoot,
  required bool mustExist,
  required String rawInput,
}) {
  final entityType = FileSystemEntity.typeSync(
    candidateAbs,
    followLinks: false,
  );
  if (entityType == FileSystemEntityType.notFound) {
    if (mustExist) {
      throw UnsafePathException('File does not exist: $rawInput');
    }
    // Walk up until we find an existing ancestor directory so symlinked parent
    // directories are still checked.
    var probe = p.dirname(candidateAbs);
    final trailing = <String>[p.basename(candidateAbs)];
    while (probe != p.dirname(probe) &&
        FileSystemEntity.typeSync(probe, followLinks: false) ==
            FileSystemEntityType.notFound) {
      trailing.add(p.basename(probe));
      probe = p.dirname(probe);
    }
    final resolvedAncestor =
        FileSystemEntity.typeSync(probe) != FileSystemEntityType.notFound
        ? Directory(probe).resolveSymbolicLinksSync()
        : probe;
    if (resolvedAncestor != resolvedRoot &&
        !p.isWithin(resolvedRoot, resolvedAncestor)) {
      throw UnsafePathException(
        'Parent directory symlink escapes project root: $rawInput',
      );
    }
    var rebuilt = resolvedAncestor;
    for (final segment in trailing.reversed) {
      rebuilt = p.join(rebuilt, segment);
    }
    return p.normalize(rebuilt);
  }

  if (entityType == FileSystemEntityType.link) {
    final targetType = FileSystemEntity.typeSync(
      candidateAbs,
      followLinks: true,
    );
    if (targetType == FileSystemEntityType.notFound) {
      throw UnsafePathException('Dangling symlink is not allowed: $rawInput');
    }
    if (mustExist && targetType != FileSystemEntityType.file) {
      throw UnsafePathException('Path is not a regular file: $rawInput');
    }
    return targetType == FileSystemEntityType.directory
        ? Directory(candidateAbs).resolveSymbolicLinksSync()
        : File(candidateAbs).resolveSymbolicLinksSync();
  }

  if (mustExist && entityType != FileSystemEntityType.file) {
    throw UnsafePathException('Path is not a regular file: $rawInput');
  }

  return entityType == FileSystemEntityType.directory
      ? Directory(candidateAbs).resolveSymbolicLinksSync()
      : File(candidateAbs).resolveSymbolicLinksSync();
}

void _assertSafeSegment(String segment, String fullPath) {
  if (segment.startsWith('.')) {
    throw UnsafePathException(
      'Dotfiles and hidden directories are not accessible: $fullPath',
    );
  }
}

void _assertNotSensitiveFile(String filename, String fullPath) {
  final lower = filename.toLowerCase();
  if (lower == '.env' ||
      lower.startsWith('.env.') ||
      _blockedBasenames.contains(lower) ||
      lower.startsWith('firebase-adminsdk')) {
    throw UnsafePathException(
      'Sensitive credential or config file is not accessible: $fullPath',
    );
  }
  final ext = p.posix.extension(lower);
  if (_blockedExtensions.contains(ext)) {
    throw UnsafePathException(
      'Keystore or key file is not accessible: $fullPath',
    );
  }
}
