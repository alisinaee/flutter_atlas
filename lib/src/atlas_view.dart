/// A typed, read-only view of an [Atlas], for architecture tests.
library;

import 'atlas.dart';

/// A screen of the app.
class AtlasScreen {
  const AtlasScreen._(this.id, this.route, this.evidence);

  /// The class name of the screen.
  final String id;

  /// The route that opens it, when one is known.
  final String? route;

  /// Where it is declared.
  final Evidence evidence;
}

/// A navigation from one screen to another.
class AtlasEdge {
  const AtlasEdge._(this.from, this.to, this.evidence);

  /// [AtlasScreen.id] of the screen that navigates.
  final String from;

  /// [AtlasScreen.id] of the screen that opens.
  final String to;

  /// Where the navigation is written.
  final Evidence evidence;
}

/// A request the app makes.
class AtlasApiCall {
  const AtlasApiCall._(this.verb, this.url, this.evidence);

  /// Such as `GET`; `?` when it cannot be read.
  final String verb;

  /// The address as far as the source spells it out.
  final String url;

  /// Where the request is made.
  final Evidence evidence;
}

/// A scanned Dart file.
class AtlasFile {
  const AtlasFile._(this.path, this.area, this.layer);

  /// Relative to the project root, with forward slashes.
  final String path;

  /// The feature area, such as `checkout`.
  final String area;

  /// `interface`, `logic`, `domain`, `data` or `shared`.
  final String layer;
}

/// One file of the project depending on another through `import`, `export` or
/// `part`.
class AtlasImport {
  const AtlasImport._(this.from, this.to);

  /// The file with the directive.
  final AtlasFile from;

  /// The file it names.
  final AtlasFile to;
}

/// The facts of an [Atlas] as typed lists that cannot be changed. Project
/// overrides are not applied.
class AtlasView {
  /// Reads the lists of [atlas].
  AtlasView(Atlas atlas)
    : screens = List.unmodifiable([
        for (final item in _maps(atlas.map['screens']))
          if (_place(item) case final evidence?)
            AtlasScreen._(
              _text(item['id']),
              item['route'] as String?,
              evidence,
            ),
      ]),
      edges = List.unmodifiable([
        for (final item in _maps(atlas.map['edges']))
          if (_place(item) case final evidence?)
            AtlasEdge._(_text(item['a']), _text(item['b']), evidence),
      ]),
      apiCalls = List.unmodifiable([
        for (final item in _maps(atlas.map['api']))
          if (_place(item) case final evidence?)
            AtlasApiCall._(_text(item['v']), _text(item['u']), evidence),
      ]),
      files = List.unmodifiable([
        for (final item in _maps(atlas.code['files']))
          AtlasFile._(_text(item['f']), _text(item['a']), _text(item['y'])),
      ]),
      findings = List.unmodifiable(atlas.findings),
      _pairs = atlas.code['imp'] as List<Object?>? ?? const [];

  /// Screens of the app.
  final List<AtlasScreen> screens;

  /// Navigations between them.
  final List<AtlasEdge> edges;

  /// Requests the app makes.
  final List<AtlasApiCall> apiCalls;

  /// Scanned files.
  final List<AtlasFile> files;

  /// What the scan's rules reported.
  final List<Finding> findings;

  final List<Object?> _pairs;

  /// Dependencies between [files].
  late final List<AtlasImport> imports = List.unmodifiable([
    for (final pair in _pairs)
      if (pair case [
        final int from,
        final int to,
      ] when from >= 0 && from < files.length && to >= 0 && to < files.length)
        AtlasImport._(files[from], files[to]),
  ]);
}

Iterable<Map<Object?, Object?>> _maps(Object? list) =>
    list is List ? list.whereType<Map<Object?, Object?>>() : const [];

String _text(Object? value) => value is String ? value : '';

Evidence? _place(Map<Object?, Object?> item) {
  final file = item['f'];
  final line = item['l'];
  if (file is! String || file.isEmpty || line is! int || line < 1) {
    return null;
  }
  return Evidence(file, line);
}
