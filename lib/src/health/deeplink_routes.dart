/// Route paths that are written out in full: go_router's `GoRoute` tree and the
/// `routes:` map of an app widget. Anything that cannot be read in full yields
/// no table at all, so that a missing route is never claimed by mistake.
library;

import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../atlas.dart';

/// Every path the app declares, and where the table starts.
class DeclaredRoutes {
  const DeclaredRoutes(this.paths, this.declaredAt);

  final Set<String> paths;
  final Evidence declaredAt;
}

/// Reads the route table of [files], or `null` when it is not fully known.
DeclaredRoutes? readDeclaredRoutes(Map<String, ParseStringResult> files) {
  final reader = _RouteReader();
  for (final parsed in files.values) {
    reader.collectConstants(parsed.unit);
  }
  for (final MapEntry(key: path, value: parsed) in files.entries) {
    reader.file = path;
    reader.parsed = parsed;
    parsed.unit.accept(reader);
    if (!reader.isKnown) return null;
  }
  final at = reader.declaredAt;
  if (at == null || reader.paths.isEmpty) return null;
  return DeclaredRoutes(reader.paths, at);
}

/// A constructor or method call, whether or not it is written with `new`/`const`.
class _Call {
  const _Call(this.node, this.name, this.arguments);

  static _Call? of(AstNode node) => switch (node) {
    InstanceCreationExpression() => _Call(
      node,
      node.constructorName.type.importPrefix?.name.lexeme ??
          node.constructorName.type.name.lexeme,
      node.argumentList,
    ),
    // `Type.of(context)` is not a construction; `.indexedStack` is.
    MethodInvocation(:final target) => _Call(
      node,
      target is! SimpleIdentifier
          ? node.methodName.name
          : node.methodName.name == 'indexedStack'
          ? target.name
          : '',
      node.argumentList,
    ),
    _ => null,
  };

  final AstNode node;
  final String name;
  final ArgumentList arguments;

  Expression? named(String label) {
    for (final argument in arguments.arguments) {
      if (argument is NamedArgument && argument.name.lexeme == label) {
        return argument.argumentExpression;
      }
    }
    return null;
  }
}

class _RouteReader extends RecursiveAstVisitor<void> {
  String file = '';
  late ParseStringResult parsed;
  bool isKnown = true;
  final Set<String> paths = {};
  Evidence? declaredAt;

  /// Constants by `name` and `Class.name`; `null` when declared twice.
  final Map<String, Expression?> constants = {};

  static const Set<String> _routeTypes = {
    'GoRoute',
    'ShellRoute',
    'StatefulShellRoute',
    'StatefulShellBranch',
  };
  static const Set<String> _appTypes = {
    'MaterialApp',
    'CupertinoApp',
    'WidgetsApp',
  };

  /// Names that mean links are interpreted by code.
  static final RegExp _custom = RegExp(
    r'\b(onGenerateRoute|onGenerateInitialRoutes|onUnknownRoute|onException|'
    r'routerDelegate|RouteInformationParser|didPushRoute|'
    r'didPushRouteInformation|defaultRouteName|routingConfig|TypedGoRoute|'
    r'GoRouteData)\b',
  );

  @override
  void visitCompilationUnit(CompilationUnit node) {
    if (_custom.hasMatch(parsed.content)) isKnown = false;
    super.visitCompilationUnit(node);
  }

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final superclass = node.extendsClause?.superclass.name.lexeme;
    if (_routeTypes.contains(superclass) || superclass == 'GoRouter') {
      isKnown = false;
    }
    super.visitClassDeclaration(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    _read(_Call.of(node)!);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    _read(_Call.of(node)!);
    super.visitMethodInvocation(node);
  }

  void _read(_Call call) {
    if (call.name == 'GoRouter') _readRouter(call);
    if (call.name == 'GoRoute') _readRoute(call);
    if (_appTypes.contains(call.name)) _readApp(call);
    if (_routeTypes.contains(call.name)) {
      final children = call.named('routes') ?? call.named('branches');
      if (children != null) _checkList(children);
    }
  }

  /// A top-level redirect can send any path anywhere.
  void _readRouter(_Call call) {
    final routes = call.named('routes');
    final error =
        '${call.named('errorBuilder')} ${call.named('errorPageBuilder')}';
    if (routes == null ||
        call.named('redirect') != null ||
        RegExp(r'Uri\.|pathSegments|queryParameters|\.go\(').hasMatch(error)) {
      isKnown = false;
      return;
    }
    _checkList(routes);
    _declare(call.node);
  }

  void _checkList(Expression routes) {
    if (routes is! ListLiteral || !routes.elements.every(_isRoute)) {
      isKnown = false;
    }
  }

  bool _isRoute(CollectionElement element) => switch (element) {
    IfElement(:final thenElement, :final elseElement) =>
      _isRoute(thenElement) && (elseElement == null || _isRoute(elseElement)),
    SpreadElement(expression: ListLiteral(:final elements)) => elements.every(
      _isRoute,
    ),
    Expression() => _routeTypes.contains(_Call.of(element)?.name),
    _ => false,
  };

  void _readRoute(_Call call) {
    var path = _text(call.named('path'), call.node, 0);
    // A relative path is only known together with its lexical parents.
    var parent = call.node.parent;
    while (path != null && !path.startsWith('/')) {
      while (parent != null && _Call.of(parent)?.name != 'GoRoute') {
        parent = parent.parent;
      }
      if (parent == null) {
        path = null;
        break;
      }
      final above = _text(_Call.of(parent)!.named('path'), parent, 0);
      path = above == null
          ? null
          : '${above.replaceAll(RegExp(r'/$'), '')}/$path';
      parent = parent.parent;
    }
    if (path == null) {
      isKnown = false;
    } else {
      paths.add(path);
    }
  }

  void _readApp(_Call call) {
    final routes = call.named('routes');
    if (routes == null) return;
    if (routes is! SetOrMapLiteral) {
      isKnown = false;
      return;
    }
    for (final element in routes.elements) {
      final key = element is MapLiteralEntry
          ? _text(element.key, element, 0)
          : null;
      if (key == null) {
        isKnown = false;
      } else {
        paths.add(key);
      }
    }
    if (call.named('home') != null) paths.add('/');
    _declare(call.node);
  }

  void _declare(AstNode node) => declaredAt ??= Evidence(
    file,
    parsed.lineInfo.getLocation(node.offset).lineNumber,
  );

  /// The value of a string written from literals and constants.
  String? _text(Expression? value, AstNode from, int depth) {
    if (value == null || depth > 6) return null;
    String? next(Expression? e) => _text(e, from, depth + 1);
    switch (value) {
      case SimpleStringLiteral():
        return value.value;
      case AdjacentStrings():
        final parts = [for (final s in value.strings) next(s)];
        return parts.contains(null) ? null : parts.join();
      case StringInterpolation():
        final parts = [
          for (final e in value.elements)
            e is InterpolationString
                ? e.value
                : next((e as InterpolationExpression).expression),
        ];
        return parts.contains(null) ? null : parts.join();
      case SimpleIdentifier():
        final owner = from.thisOrAncestorOfType<ClassDeclaration>();
        final scoped = owner == null
            ? null
            : constants['${owner.namePart.typeName.lexeme}.${value.name}'];
        return next(scoped ?? constants[value.name]);
      case PrefixedIdentifier():
        return next(constants[value.name]);
      case _:
        return null;
    }
  }

  void collectConstants(CompilationUnit unit) {
    void add(String name, Expression? value) =>
        constants[name] = constants.containsKey(name) ? null : value;
    for (final node in unit.declarations) {
      if (node is TopLevelVariableDeclaration && node.variables.isConst) {
        for (final v in node.variables.variables) {
          add(v.name.lexeme, v.initializer);
        }
      }
      if (node is! ClassDeclaration) continue;
      final body = node.body;
      if (body is! BlockClassBody) continue;
      for (final member in body.members.whereType<FieldDeclaration>()) {
        if (!member.isStatic || !member.fields.isConst) continue;
        for (final v in member.fields.variables) {
          add(
            '${node.namePart.typeName.lexeme}.${v.name.lexeme}',
            v.initializer,
          );
        }
      }
    }
  }
}
