import 'dart:convert';

import '../atlas.dart';
import 'assets.g.dart';

final RegExp _placeholderPattern = RegExp(
  r'__ATLAS_TITLE__|/\*__ATLAS_CSS__\*/|/\*__ATLAS_DATA__\*/|/\*__ATLAS_JS__\*/',
);

/// Renders [atlas] as a single self-contained offline HTML report.
///
/// CSS, JavaScript, and report data are all inlined so the file works without
/// network access or companion files. When [projectRoot] is provided, source
/// links can open files in VS Code, Cursor, or Android Studio / IntelliJ.
String renderHtml(Atlas atlas, {String? projectRoot}) {
  final normalizedRoot = _normalizeProjectRoot(projectRoot);
  final safeRepoUrl = sanitizeRepositoryUrl(atlas.meta.repositoryUrl);
  final payload = <String, Object?>{
    'schema': atlasSchemaVersion,
    'meta': <String, Object?>{
      'name': atlas.meta.name,
      'package': atlas.meta.package,
      'generatedAt': atlas.meta.generatedAt.toUtc().toIso8601String(),
      'toolVersion': atlas.meta.toolVersion,
      if (atlas.meta.commit != null) 'commit': atlas.meta.commit,
      'dirty': atlas.meta.dirty,
      'repositoryUrl': ?safeRepoUrl,
    },
    'map': atlas.map,
    'code': atlas.code,
    'findings': [for (final finding in atlas.findings) finding.toJson()],
    'projectRoot': ?normalizedRoot,
  };

  final replacements = <String, String>{
    '__ATLAS_TITLE__': '${_escapeHtml(atlas.meta.name)} — Flutter project map',
    '/*__ATLAS_CSS__*/': reportCss,
    '/*__ATLAS_DATA__*/': encodeJsonForScript(payload),
    '/*__ATLAS_JS__*/': reportJs,
  };

  return reportHtmlTemplate.replaceAllMapped(
    _placeholderPattern,
    (match) => replacements[match.group(0)] ?? match.group(0)!,
  );
}

/// Serializes [value] as JSON safe to embed inside a `<script>` element.
///
/// Escapes `<`, U+2028, and U+2029 so project text can never close the script
/// tag or break JavaScript parsers.
String encodeJsonForScript(Object? value) {
  return jsonEncode(value)
      .replaceAll('<', r'\u003c')
      .replaceAll('\u2028', r'\u2028')
      .replaceAll('\u2029', r'\u2029');
}

/// Returns a cleaned HTTPS repository URL, or `null` if [raw] is unsafe or
/// invalid.
///
/// Rejects non-HTTPS schemes (`http:`, `javascript:`, `data:`, `file:`, etc.),
/// URLs without a host, and URLs containing embedded credentials.
String? sanitizeRepositoryUrl(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;
  if (uri.scheme.toLowerCase() != 'https') return null;
  if (uri.host.isEmpty) return null;
  if (uri.userInfo.isNotEmpty) return null;
  var path = uri.path.replaceAll(RegExp(r'/+$'), '');
  path = path.replaceAll(RegExp(r'\.git$', caseSensitive: false), '');
  final port = uri.hasPort && uri.port != 443 ? ':${uri.port}' : '';
  return 'https://${uri.host}$port$path';
}

String? _normalizeProjectRoot(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  return trimmed.isEmpty ? null : trimmed;
}

String _escapeHtml(String value) {
  return value
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&#39;');
}
