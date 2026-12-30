/// `MaterialApp`, `CupertinoApp`, `WidgetsApp` and GetX apps: `home`,
/// `routes`, `initialRoute`, `onUnknownRoute` and `routerConfig`.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../types/analysis.dart';
import 'route_table.dart';

const Set<String> _apps = {
  'MaterialApp',
  'CupertinoApp',
  'WidgetsApp',
  'GetMaterialApp',
  'GetCupertinoApp',
};

/// Adds the routes and start screens declared on application widgets.
void readAppWidgets(RouteTable table) {
  final analysis = table.analysis;
  _readBuilderEntries(table);
  for (final call in analysis.calls.calls) {
    final target = call.target;
    final app =
        call.constructed ?? (target is SimpleIdentifier ? target.name : null);
    if (app == null || !_apps.contains(app)) continue;

    final routes = call.named('routes');
    if (routes != null) readRouteMap(table, routes, const Env(), 0);

    final home = call.named('home');
    if (home != null) _addHome(table, home, null);
    final initial = call.named('initialRoute');
    if (initial != null) {
      table.startAt(initial, analysis.evaluator.text(initial), 'initialRoute');
    }
    final unknown = call.named('onUnknownRoute');
    if (unknown != null) {
      final found = table.finder.find(unknown);
      if (found.screens.isNotEmpty) {
        table.starts.add(AppStart(unknown, found.screens, 'onUnknownRoute'));
      }
    }
    // Without an explicit start the router opens "/".
    final router =
        call.named('onGenerateRoute') ??
        call.named('routerConfig') ??
        call.named('routerDelegate') ??
        routes;
    if (home == null &&
        initial == null &&
        router != null &&
        !table.hasInitialLocation) {
      table.startAt(router, const Text.fixed('/'), 'initialRoute');
    }
  }
}

/// A map of page builders is a route table wherever it is put together: in a
/// variable, a getter, branches, or `routes[Page.route] = ...`.
void _readBuilderEntries(RouteTable table) {
  final collector = _BuilderEntries();
  for (final unit in table.analysis.project.units) {
    unit.unit.accept(collector);
  }
  for (final (key, value, at) in collector.entries) {
    final path = table.analysis.evaluator.text(key).text;
    if (!path.startsWith('/') && !_routeKey.hasMatch(key.toSource())) continue;
    table.add(
      RouteEntry(
        screens: table.finder.find(value).screens,
        system: 'routes',
        at: at,
        path: path,
        name: path,
      ),
    );
  }
}

final RegExp _routeKey = RegExp(r'(^|\.)(route|routeName|ROUTE_NAME)$');

class _BuilderEntries extends RecursiveAstVisitor<void> {
  final List<(Expression, FunctionExpression, AstNode)> entries = [];

  void _add(Expression key, Expression value, AstNode at) {
    if (value is FunctionExpression &&
        value.parameters?.parameters.length == 1) {
      entries.add((key, value, at));
    }
  }

  @override
  void visitMapLiteralEntry(MapLiteralEntry node) {
    _add(node.key, node.value, node);
    super.visitMapLiteralEntry(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final target = node.leftHandSide;
    if (target is IndexExpression) _add(target.index, node.rightHandSide, node);
    super.visitAssignmentExpression(node);
  }
}

/// `home: signedIn ? Main() : Login()` starts on either, so each side keeps
/// its own condition.
void _addHome(RouteTable table, Expression home, String? condition) {
  if (home is ConditionalExpression) {
    final test = home.condition.toSource();
    final outer = condition == null ? '' : '$condition && ';
    _addHome(table, home.thenExpression, '$outer$test');
    _addHome(table, home.elseExpression, '$outer!($test)');
    return;
  }
  final found = table.finder.find(home);
  if (found.screens.isNotEmpty) {
    table.starts.add(
      AppStart(home, found.screens, 'home', condition: condition),
    );
  }
}

/// Reads a `Map<String, WidgetBuilder>`, following names and functions.
void readRouteMap(RouteTable table, Expression routes, Env env, int depth) {
  if (depth > 6) return;
  final analysis = table.analysis;
  void next(Expression? e) {
    if (e != null) readRouteMap(table, e, env, depth + 1);
  }

  if (routes is SetOrMapLiteral) {
    for (final element in routes.elements) {
      _entry(table, element, env, depth);
    }
    return;
  }
  if (routes is SimpleIdentifier) {
    final declaration = analysis.resolver.lookup(routes.name, routes);
    switch (declaration) {
      case LocalDeclaration():
        declaration.values.forEach(next);
      case FieldDeclarationRef():
        next(declaration.variable.initializer);
      case FunctionRef():
        returnedExpressions(declaration.function.body).forEach(next);
      case _:
        break;
    }
    return;
  }
  if (routes is PrefixedIdentifier) {
    final type = routes.prefix.name;
    next(analysis.project.field(type, routes.identifier.name)?.initializer);
    final getter = analysis.project.method(type, routes.identifier.name);
    returnedExpressions(getter?.body).forEach(next);
    return;
  }
  final call = analysis.calls.callAt(routes);
  if (call == null) return;
  for (final function in analysis.calls.targets(call)) {
    returnedExpressions(function.body).forEach(next);
  }
}

void _entry(RouteTable table, CollectionElement element, Env env, int depth) {
  if (element is SpreadElement) {
    readRouteMap(table, element.expression, env, depth + 1);
  } else if (element is IfElement) {
    _entry(table, element.thenElement, env, depth);
    final other = element.elseElement;
    if (other != null) _entry(table, other, env, depth);
  } else if (element is MapLiteralEntry) {
    final key = table.analysis.evaluator.text(element.key, env).text;
    table.add(
      RouteEntry(
        screens: table.finder.find(element.value, env).screens,
        system: 'routes',
        at: element,
        path: key,
        name: key,
        argument: RouteTable.argumentType(element.value),
      ),
    );
  }
}
