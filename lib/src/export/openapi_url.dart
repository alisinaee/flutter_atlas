/// Reads the address of a request, as the map writes it, into the parts an
/// OpenAPI document needs. `{...}` marks a part known only at run time.
library;

/// One piece of an address: written text, or a run-time [expression].
class _Piece {
  const _Piece.text(this.text) : expression = null;
  const _Piece.hole(String this.expression) : text = '';

  final String text;
  final String? expression;
}

/// A path parameter of a template.
class PathParameter {
  const PathParameter(this.name, this.expression);

  /// Name used between braces in the path.
  final String name;

  /// The source expression it stands for.
  final String expression;
}

/// The parts of one request address.
class AppUrl {
  const AppUrl({
    this.path = const [],
    this.server,
    this.serverExpression,
    this.queryNames = const [],
    this.hasUnreadableQuery = false,
    this.problem,
    this.shown = '',
  });

  /// Path text between parameters; `path.length == parameters.length + 1`.
  final List<(String, String?)> path;

  /// `scheme://host`, when the source spells it out.
  final String? server;

  /// The origin, when part of it is known only at run time.
  final String? serverExpression;

  /// Query parameter names that are written out. Values are never kept.
  final List<String> queryNames;

  /// Whether some of the query is built at run time.
  final bool hasUnreadableQuery;

  /// Why there is no usable path, or null when there is one.
  final String? problem;

  /// The address without its query, for showing.
  final String shown;

  /// The path parameters in order, with names unique within the path.
  List<PathParameter> get parameters {
    final used = <String, int>{};
    return [
      for (final (_, expression) in path)
        if (expression != null)
          () {
            final base = parameterName(expression);
            final count = used.update(base, (n) => n + 1, ifAbsent: () => 1);
            return PathParameter(count == 1 ? base : '$base$count', expression);
          }(),
    ];
  }

  /// The path with `{}` for each parameter: equal for equivalent templates.
  String get shape => [
    for (final (text, hole) in path) '$text${hole == null ? '' : '{}'}',
  ].join();

  /// The path template, with the given parameter names.
  String template(List<String> names) {
    var next = 0;
    return [
      for (final (text, hole) in path)
        '$text${hole == null ? '' : '{${names[next++]}}'}',
    ].join();
  }
}

final RegExp _scheme = RegExp(r'^[A-Za-z][A-Za-z0-9+.\-]*://');
final RegExp _serverName = RegExp(
  r'base|host|url|uri|origin|server|endpoint|domain|authority',
  caseSensitive: false,
);
final RegExp _letterOrDigit = RegExp('[A-Za-z0-9]');

/// Parses [address].
AppUrl parseAppUrl(String address) {
  final pieces = _split(address);
  if (pieces == null) {
    return AppUrl(
      problem: 'The address expression is incomplete.',
      shown: address.split('?').first,
    );
  }
  final (beforeQuery, query) = _cutQuery(pieces);
  final shown = beforeQuery.map(_written).join();
  final (origin, rest) = _cutOrigin(beforeQuery);
  final path = _segments(rest);
  final literal = path.map((part) => part.$1).join();
  // Without a written word, only the root of a server is a known path.
  final isRoot =
      path.every((part) => part.$2 == null) &&
      (literal == '/' ||
          (literal.isEmpty && _scheme.hasMatch(beforeQuery.first.text)));
  if (!literal.contains(_letterOrDigit) && !isRoot) {
    return AppUrl(
      problem: 'The path is known only when the app runs.',
      shown: shown,
    );
  }
  if (!literal.startsWith('/') || path.first.$1.isEmpty) {
    path[0] = ('/${path.first.$1}', path.first.$2);
  }
  final runtime = origin.any((piece) => piece.expression != null);
  final written = origin.map(_written).join();
  return AppUrl(
    path: path,
    server: runtime || written.isEmpty ? null : written,
    serverExpression: runtime ? written : null,
    queryNames: _queryNames(query),
    hasUnreadableQuery: _queryParts(query).any((part) => _name(part) == null),
    shown: shown,
  );
}

String _written(_Piece piece) =>
    piece.expression == null ? piece.text : '{${piece.expression}}';

/// Splits at matching braces, or null when they do not match.
List<_Piece>? _split(String address) {
  final pieces = <_Piece>[];
  var depth = 0;
  var start = 0;
  for (var i = 0; i < address.length; i++) {
    if (address[i] == '{') {
      if (depth == 0) {
        if (i > start) pieces.add(_Piece.text(address.substring(start, i)));
        start = i + 1;
      }
      depth++;
    } else if (address[i] == '}') {
      if (depth == 0) return null;
      depth--;
      if (depth == 0) {
        pieces.add(_Piece.hole(address.substring(start, i)));
        start = i + 1;
      }
    }
  }
  if (depth != 0) return null;
  if (start < address.length) pieces.add(_Piece.text(address.substring(start)));
  return pieces;
}

/// The pieces before `?` or `#`, and those of the query.
(List<_Piece>, List<_Piece>) _cutQuery(List<_Piece> pieces) {
  for (var i = 0; i < pieces.length; i++) {
    final at = pieces[i].text.indexOf(RegExp('[?#]'));
    if (at < 0) continue;
    final text = pieces[i].text;
    return (
      [...pieces.take(i), if (at > 0) _Piece.text(text.substring(0, at))],
      text[at] == '#'
          ? const []
          : [_Piece.text(text.substring(at + 1)), ...pieces.skip(i + 1)],
    );
  }
  return (pieces, const []);
}

/// Separates the server part from the path.
(List<_Piece>, List<_Piece>) _cutOrigin(List<_Piece> pieces) {
  if (pieces.isEmpty) return (const [], const []);
  final first = pieces.first;
  final scheme = _scheme.firstMatch(first.text)?.group(0);
  if (scheme == null) {
    final base = first.expression;
    if (base == null || !_serverName.hasMatch(parameterName(base))) {
      return (const [], pieces);
    }
    return ([first], pieces.sublist(1));
  }
  var from = scheme.length;
  for (var i = 0; i < pieces.length; i++, from = 0) {
    final slash = pieces[i].text.indexOf('/', from);
    if (slash < 0) continue;
    final text = pieces[i].text;
    return (
      [...pieces.take(i), _Piece.text(text.substring(0, slash))],
      [_Piece.text(text.substring(slash)), ...pieces.skip(i + 1)],
    );
  }
  return (pieces, const []);
}

List<(String, String?)> _segments(List<_Piece> pieces) {
  final parts = <(String, String?)>[];
  var text = '';
  for (final piece in pieces) {
    if (piece.expression == null) {
      text += piece.text;
    } else {
      parts.add((text, piece.expression));
      text = '';
    }
  }
  return parts..add((text, null));
}

/// The query split at `&`, each part as written text and whether a run-time
/// value comes before its `=`.
List<(String, bool)> _queryParts(List<_Piece> query) {
  final parts = <(String, bool)>[];
  var name = '';
  var runtimeName = false;
  var inValue = false;
  void close() {
    if (name.isNotEmpty || runtimeName) parts.add((name, runtimeName));
    name = '';
    runtimeName = false;
    inValue = false;
  }

  for (final piece in query) {
    if (piece.expression != null) {
      if (!inValue) runtimeName = true;
      continue;
    }
    for (final char in piece.text.split('')) {
      if (char == '&') {
        close();
      } else if (char == '=') {
        inValue = true;
      } else if (!inValue) {
        name += char;
      }
    }
  }
  close();
  return parts;
}

String? _name((String, bool) part) => part.$2 ? null : part.$1.trim();

List<String> _queryNames(List<_Piece> query) => [
  for (final part in _queryParts(query))
    if (_name(part) case final String name when name.isNotEmpty) name,
];

const Set<String> _vagueNames = {'id', 'name', 'value', 'key'};
final RegExp _identifierChain = RegExp(
  r'^[A-Za-z_]\w*(?:[!?]*\.[A-Za-z_]\w*)*[!?]*$',
);
final RegExp _wrappedValue = RegExp(r'^[\w.]+\(\s*([A-Za-z_][\w.!?]*)\s*\)$');

/// A readable parameter name for a source [expression]: `widget.game.id`
/// gives `gameId`, `Uri.encodeComponent(tag)` gives `tag`, anything that is
/// not a simple name gives `param`.
String parameterName(String expression) {
  var source = expression.trim();
  source = _wrappedValue.firstMatch(source)?.group(1) ?? source;
  source = source.replaceFirst(RegExp(r'\.toString\(\)$'), '');
  if (!_identifierChain.hasMatch(source)) return 'param';
  final names = [
    for (final part in source.split('.'))
      part.replaceAll(RegExp(r'[!?]|^_+'), ''),
  ];
  final last = names.last;
  if (names.length > 1 && _vagueNames.contains(last)) {
    final owner = names[names.length - 2];
    return '$owner${last[0].toUpperCase()}${last.substring(1)}';
  }
  return last.isEmpty ? 'param' : last;
}
