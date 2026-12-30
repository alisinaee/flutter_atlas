/// go_router: `GoRoute`, shell routes, nested relative paths, redirects and
/// typed routes.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../../types/analysis.dart';
import 'route_table.dart';

/// Adds go_router routes.
void readGoRouter(RouteTable table) {
  _readTypedRoutes(table);
  final reader = _Reader(table);
  final calls = table.analysis.calls.calls;
  final project = table.analysis.project;
  bool creates(Call call, String type) =>
      call.constructed != null && project.isA(call.constructed, type);

  for (final call in calls) {
    if (!creates(call, 'GoRouter')) continue;
    final initial = call.named('initialLocation');
    if (initial != null) {
      table.hasInitialLocation = true;
      table.startAt(
        initial,
        table.analysis.evaluator.text(initial),
        'initialLocation',
      );
    }
    final routes = call.named('routes') ?? call.at(0);
    if (routes != null) reader.walk(routes, '', 0);
    reader.redirect(call.named('redirect'));
    reader.fallback(call.named('errorBuilder'));
    reader.fallback(call.named('errorPageBuilder'));
  }
  // Routes kept in lists that no router expression leads to.
  for (final call in calls) {
    if (!creates(call, 'GoRoute') || reader.visited.contains(call)) continue;
    reader.route(call, '', 0);
  }
}

class _Reader {
  _Reader(this.table);

  final RouteTable table;
  final Set<Call> visited = {};

  Analysis get analysis => table.analysis;

  /// Walks an expression that holds routes.
  void walk(Expression e, String parent, int depth) {
    if (depth > 12) return;
    void next(Expression? x) {
      if (x != null) walk(x, parent, depth + 1);
    }

    switch (e) {
      case ListLiteral():
        for (final element in e.elements) {
          _element(element, parent, depth);
        }
      case ConditionalExpression():
        next(e.thenExpression);
        next(e.elseExpression);
      case SimpleIdentifier():
        final declaration = analysis.resolver.lookup(e.name, e);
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
      case PrefixedIdentifier():
        _staticMember(e.prefix, e.identifier.name, next);
      case PropertyAccess():
        _staticMember(e.realTarget, e.propertyName.name, next);
      case _:
        final call = analysis.calls.callAt(e);
        if (call == null) return;
        if (call.constructed != null) {
          route(call, parent, depth);
          return;
        }
        for (final function in analysis.calls.targets(call)) {
          returnedExpressions(function.body).forEach(next);
        }
        // `list.map(...)`, `[...].toList()`
        final target = call.target;
        if (analysis.calls.targets(call).isEmpty && target != null) {
          next(target);
        }
    }
  }

  void _staticMember(
    Expression target,
    String name,
    void Function(Expression?) next,
  ) {
    final type =
        target is SimpleIdentifier &&
            analysis.project.classNamed(target.name) != null
        ? target.name
        : analysis.resolver.typeOf(target)?.name;
    if (type == null) return;
    next(analysis.project.field(type, name)?.initializer);
    returnedExpressions(
      analysis.project.method(type, name)?.body,
    ).forEach(next);
  }

  void _element(CollectionElement element, String parent, int depth) {
    if (element is Expression) walk(element, parent, depth + 1);
    if (element is SpreadElement) walk(element.expression, parent, depth + 1);
    if (element is IfElement) {
      _element(element.thenElement, parent, depth);
      final other = element.elseElement;
      if (other != null) _element(other, parent, depth);
    }
    if (element is ForElement) _element(element.body, parent, depth);
  }

  /// Reads one route or shell construction.
  void route(Call call, String parent, int depth) {
    final project = analysis.project;
    final name = call.constructed!;
    if (project.isA(name, 'GoRoute')) {
      visited.add(call);
      _goRoute(call, parent, depth);
    } else if (project.isA(name, 'ShellRoute') ||
        project.isA(name, 'StatefulShellRoute') ||
        name == 'StatefulShellBranch') {
      // Shell widgets surround their children; they have no path of their own.
      for (final builder in [
        call.named('builder'),
        call.named('pageBuilder'),
      ]) {
        if (builder == null) continue;
        table.add(
          RouteEntry(
            screens: table.finder.find(builder).screens,
            system: 'go_router shell',
            at: call.node,
          ),
        );
      }
      for (final label in ['routes', 'branches']) {
        final children = call.named(label);
        if (children != null) walk(children, parent, depth + 1);
      }
      redirect(call.named('redirect'));
    } else {
      // A project function or class that builds routes.
      final declared = project.classNamed(name, call.unit);
      for (final a in call.arguments.arguments) {
        if (declared != null && a.argumentExpression is ListLiteral) {
          walk(a.argumentExpression, parent, depth + 1);
        }
      }
    }
  }

  void _goRoute(Call call, String parent, int depth) {
    final evaluator = analysis.evaluator;
    final pathArgument = call.named('path') ?? call.at(0);
    if (pathArgument == null) return;
    final path = RouteTable.join(parent, evaluator.text(pathArgument).text);
    final routeName = call.named('name');

    final builders = [
      for (final a in call.arguments.arguments)
        if (!identical(a.argumentExpression, pathArgument) &&
            (a is! NamedArgument ||
                const {'builder', 'pageBuilder'}.contains(a.name.lexeme) ||
                a.argumentExpression is FunctionExpression &&
                    !const {'redirect', 'onExit'}.contains(a.name.lexeme)))
          a.argumentExpression,
    ];
    final screens = <ClassInfo>{};
    String? argument;
    for (final builder in builders) {
      screens.addAll(table.finder.find(builder).screens);
      argument ??= RouteTable.argumentType(builder);
    }
    table.add(
      RouteEntry(
        screens: screens,
        system: 'go_router',
        at: call.node,
        path: path,
        name: routeName == null ? null : evaluator.text(routeName).text,
        argument: argument,
      ),
    );
    redirect(call.named('redirect'));
    final children = call.named('routes');
    if (children != null) walk(children, path, depth + 1);
  }

  /// Every location a redirect returns is a way into that screen.
  void redirect(Expression? redirect) {
    if (redirect == null) return;
    final List<Expression> returned;
    if (redirect is FunctionExpression) {
      returned = returnedExpressions(redirect.body);
    } else if (redirect is SimpleIdentifier) {
      final declaration = analysis.resolver.lookup(redirect.name, redirect);
      returned = declaration is FunctionRef
          ? returnedExpressions(declaration.function.body)
          : const [];
    } else {
      final call = analysis.calls.callAt(redirect);
      returned = [
        if (call != null)
          for (final f in analysis.calls.targets(call))
            ...returnedExpressions(f.body),
      ];
    }
    for (final e in returned) {
      if (e is NullLiteral) continue;
      for (final value in analysis.evaluator.texts(e)) {
        table.startAt(e, value, 'redirect');
      }
    }
  }

  void fallback(Expression? builder) {
    if (builder == null) return;
    table.add(
      RouteEntry(
        screens: table.finder.find(builder).screens,
        system: 'errorBuilder',
        at: builder,
      ),
    );
  }
}

/// `@TypedGoRoute<HomeRoute>(path: '/', routes: [TypedGoRoute<X>(...)])`.
void _readTypedRoutes(RouteTable table) {
  final project = table.analysis.project;
  for (final cls in project.allClasses) {
    if (!project.isA(cls.name, 'GoRouteData')) continue;
    final screens = <ClassInfo>{
      for (final method in ['build', 'buildPage'])
        ...table.finder.findReturned(cls.methods[method]?.body).screens,
    };
    if (screens.isNotEmpty) table.finder.routeClasses[cls.name] = screens;
  }

  void typed(String? type, ArgumentList? arguments, String parent, AstNode at) {
    var path = parent;
    Expression? routes;
    String? name;
    for (final a in arguments?.arguments ?? <Argument>[]) {
      if (a is! NamedArgument) continue;
      final value = a.argumentExpression;
      if (a.name.lexeme == 'path') {
        path = RouteTable.join(
          parent,
          table.analysis.evaluator.text(value).text,
        );
      } else if (a.name.lexeme == 'name') {
        name = table.analysis.evaluator.text(value).text;
      } else if (a.name.lexeme == 'routes' || a.name.lexeme == 'branches') {
        routes = value;
      }
    }
    final screens = table.finder.routeClasses[type];
    if (screens != null) {
      table.add(
        RouteEntry(
          screens: screens,
          system: 'go_router typed',
          at: at,
          path: path,
          name: name,
        ),
      );
    }
    if (routes is! ListLiteral) return;
    for (final element in routes.elements) {
      if (element is MethodInvocation) {
        typed(
          _typeArgument(element.typeArguments),
          element.argumentList,
          path,
          element,
        );
      } else if (element is InstanceCreationExpression) {
        typed(
          _typeArgument(element.constructorName.type.typeArguments),
          element.argumentList,
          path,
          element,
        );
      }
    }
  }

  for (final cls in project.allClasses) {
    for (final annotation in cls.metadata) {
      if (!annotation.name.name.startsWith('Typed')) continue;
      typed(
        _typeArgument(annotation.typeArguments),
        annotation.arguments,
        '',
        annotation,
      );
    }
  }
}

String? _typeArgument(TypeArgumentList? list) =>
    TypeRef.of(list?.arguments.firstOrNull)?.name;
