import 'dart:convert';

import '../atlas.dart';
import '../project/project_layer.dart';
import '../texts/language_filter.dart';
import 'assets.g.dart';

final RegExp _placeholderPattern = RegExp(
  r'__ATLAS_TITLE__|/\*__ATLAS_CSS__\*/|/\*__ATLAS_DATA__\*/|/\*__ATLAS_JS__\*/',
);

/// Renders [atlas] as a single self-contained offline HTML report.
///
/// CSS, JavaScript, and report data are all inlined so the file works without
/// network access or companion files. When [projectRoot] is provided, source
/// links can open files in VS Code, Cursor, or Android Studio / IntelliJ.
/// [languages] limits the translations in the page; null keeps all of them.
///
/// A non-empty [project] replaces the map and findings of [atlas] with its own
/// and adds its views, coverage and problems. [panel] is `{landing?,
/// hiddenTabs, order}` and [notes] are stored notes as `AtlasNote.toJson()`
/// writes them. Without the three the page data is the same as before.
String renderHtml(
  Atlas atlas, {
  String? projectRoot,
  List<String>? languages,
  ProjectView? project,
  Map<String, Object?>? panel,
  List<Map<String, Object?>> notes = const [],
}) {
  final layer = project == null || project.isEmpty ? null : project;
  final map = layer?.map ?? atlas.map;
  final findings = layer?.findings ?? atlas.findings;
  final shown = languages == null
      ? (map: map, code: atlas.code)
      : filterLanguages(map: map, code: atlas.code, languages: languages);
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
      if (atlas.meta.unreadFiles.isNotEmpty)
        'unreadFiles': [
          for (final file in atlas.meta.unreadFiles) file.toJson(),
        ],
    },
    'map': shown.map,
    'code': shown.code,
    'findings': [for (final finding in findings) finding.toJson()],
    'projectRoot': ?normalizedRoot,
    if (layer != null) 'project': layer.toPayload(),
    if (_hasSettings(panel)) 'panel': panel,
    if (notes.isNotEmpty) 'notes': notes,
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

bool _hasSettings(Map<String, Object?>? panel) =>
    panel != null &&
    panel.values.any(
      (value) => value != null && !(value is List && value.isEmpty),
    );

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
