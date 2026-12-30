/// Qlevar router: lists of `QRoute` with `children`, whose paths are appended
/// to the parent's.
library;

import '../../types/analysis.dart';
import 'package_routes.dart';
import 'route_table.dart';

const String _package = 'qlevar_router';

/// Adds Qlevar routes.
void readQlevar(RouteTable table) {
  final routes = [
    for (final call in table.analysis.calls.calls)
      if (_isRoute(call) && usesPackage(table, call.node, _package)) call,
  ];
  final children = {for (final route in routes) route: _children(table, route)};
  final nested = {for (final list in children.values) ...list};

  void add(Call route, String? parent, int depth) {
    if (depth > 12) return;
    final written = readableText(table, route.named('path'));
    final path = written == null || parent == null
        ? null
        : _join(parent, written.replaceAll(_pattern, ''));
    final builder = route.named('builder') ?? route.named('builderChild');
    if (builder != null) {
      table.add(
        RouteEntry(
          screens: table.finder.find(builder).screens,
          system: 'qlevar',
          at: route.node,
          path: path,
          name: readableText(table, route.named('name')),
          argument: RouteTable.argumentType(builder),
        ),
      );
    }
    for (final child in children[route] ?? const <Call>[]) {
      add(child, path, depth + 1);
    }
  }

  for (final route in routes) {
    if (!nested.contains(route)) add(route, '', 0);
  }
  _readInitialPath(table);
}

/// `:id(^[0-9]+$)`: the pattern is not part of the path.
final RegExp _pattern = RegExp(r'\(.*\)(?=/|$)');

String _join(String parent, String child) {
  final base = parent.endsWith('/')
      ? parent.substring(0, parent.length - 1)
      : parent;
  final rest = child.startsWith('/') ? child : '/$child';
  if (rest == '/') return base.isEmpty ? '/' : base;
  return '$base$rest';
}

List<Call> _children(RouteTable table, Call route) => [
  for (final value in listValues(table, route.named('children')))
    if (table.analysis.calls.callAt(value) case final Call child
        when _isRoute(child))
      child,
];

/// `QRoute(..)` or `QRoute.withChild(..)`.
bool _isRoute(Call call) =>
    call.constructed == 'QRoute' ||
    call.name == 'withChild' && call.target?.toSource() == 'QRoute';

void _readInitialPath(RouteTable table) {
  for (final call in table.analysis.calls.constructionsOf('QRouterDelegate')) {
    final initial = call.named('initPath');
    if (initial == null || !usesPackage(table, call.node, _package)) continue;
    table.hasInitialLocation = true;
    table.startAt(initial, table.analysis.evaluator.text(initial), 'initPath');
  }
}
