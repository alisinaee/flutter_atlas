/// Routemaster: the `routes:` map of a `RouteMap`, with its redirects.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../../types/analysis.dart';
import 'package_routes.dart';
import 'route_table.dart';

/// Adds Routemaster routes.
void readRoutemaster(RouteTable table) {
  final redirects = <({MapLiteralEntry at, String? path, String target})>[];
  for (final call in table.analysis.calls.constructionsOf('RouteMap')) {
    if (!usesPackage(table, call.node, 'routemaster')) continue;
    for (final entry in mapEntries(table, call.named('routes'))) {
      final path = readableText(table, entry.key);
      final target = _redirect(table, entry.value);
      if (target != null) {
        redirects.add((at: entry, path: path, target: target));
      }
      table.add(
        RouteEntry(
          screens: table.finder.find(entry.value).screens,
          system: 'routemaster',
          at: entry,
          path: path,
        ),
      );
    }
  }
  // Once every route is known, a redirect leads where its target does.
  for (final redirect in redirects) {
    table.add(
      RouteEntry(
        screens: table.resolve(Text.fixed(redirect.target)),
        system: 'routemaster redirect',
        at: redirect.at,
        path: redirect.path,
      ),
    );
  }
}

/// The target of a route that answers `Redirect(..)`.
String? _redirect(RouteTable table, Expression value) {
  if (value is! FunctionExpression) return null;
  for (final returned in returnedExpressions(value.body)) {
    final call = table.analysis.calls.callAt(returned);
    if (call?.constructed == 'Redirect') {
      return readableText(table, call!.at(0));
    }
  }
  return null;
}
