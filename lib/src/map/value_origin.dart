/// Follows an expression to where its value was made: through variables,
/// fields, parameters and the project functions that return it. Used for
/// package objects built by chained calls, such as database references.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../types/analysis.dart';

/// Looks up the value of a sub-expression.
typedef Follow<T> = T? Function(Expression expression, Env env);

/// Walks expressions until [read] recognises one.
class ValueOrigin<T> {
  ValueOrigin(this.analysis, {required this.read, this.fallback});

  final Analysis analysis;

  /// The value [expression] spells out itself, such as a package call.
  final T? Function(Expression expression, Env env, Follow<T> follow) read;

  /// What is still known when nothing can be followed, such as a declared type.
  final T? Function(Expression expression, Env env)? fallback;

  static const int _maxDepth = 12;
  int _depth = 0;

  /// The value of [expression] under [env], or `null`.
  T? of(Expression? expression, [Env env = const Env()]) {
    if (expression == null || _depth >= _maxDepth) return null;
    _depth++;
    try {
      return read(expression, env, of) ??
          _followed(expression, env) ??
          fallback?.call(expression, env);
    } finally {
      _depth--;
    }
  }

  T? _followed(Expression e, Env env) => switch (e) {
    AwaitExpression() => of(e.expression, env),
    ParenthesizedExpression() => of(e.expression, env),
    PostfixExpression() => of(e.operand, env),
    AsExpression() => of(e.expression, env),
    CascadeExpression() => of(e.target, env),
    AssignmentExpression() => of(e.rightHandSide, env),
    BinaryExpression() => of(e.leftOperand, env) ?? of(e.rightOperand, env),
    ConditionalExpression() =>
      of(e.thenExpression, env) ?? of(e.elseExpression, env),
    SimpleIdentifier() => _named(e, env),
    PrefixedIdentifier() => _member(e.prefix, e.identifier.name, env),
    PropertyAccess() => _member(e.realTarget, e.propertyName.name, env),
    _ => _returned(e, env),
  };

  T? _named(SimpleIdentifier e, Env env) {
    switch (analysis.resolver.lookup(e.name, e)) {
      case LocalDeclaration(:final values):
        for (final value in values) {
          // `ref = ref.where(..)` says nothing about where `ref` started.
          if (e.offset >= value.offset && e.end <= value.end) continue;
          final found = of(value, env);
          if (found != null) return found;
        }
      case FieldDeclarationRef(:final variable):
        return _field(variable, env);
      case FunctionRef(:final function):
        return _body(function, env);
      case ParameterDeclaration(:final parameter, :final function):
        return of(env.argument(parameter, function).argument, env);
      case ClassRef() || null:
        break;
    }
    return null;
  }

  T? _member(Expression target, String name, Env env) {
    final type =
        analysis.resolver.typeOf(target)?.name ??
        (target is SimpleIdentifier ? target.name : null);
    if (type == null) return null;
    final field = analysis.project.field(type, name);
    if (field != null) return _field(field, env);
    final getter = analysis.project.method(type, name);
    return getter != null && getter.isGetter ? _body(getter, env) : null;
  }

  /// A field's initializer, or the one a constructor gives it.
  T? _field(VariableInfo field, Env env) {
    final direct = of(field.initializer, env);
    if (direct != null) return direct;
    for (final ctor in field.owner?.constructors.values ?? <FunctionInfo>[]) {
      final node = ctor.node;
      if (node is! ConstructorDeclaration) continue;
      for (final initializer in node.initializers) {
        if (initializer is ConstructorFieldInitializer &&
            initializer.fieldName.name == field.name) {
          return of(initializer.expression, env);
        }
      }
    }
    return null;
  }

  T? _body(FunctionInfo function, Env env) {
    for (final value in returnedExpressions(function.body)) {
      final found = of(value, env);
      if (found != null) return found;
    }
    return null;
  }

  T? _returned(Expression e, Env env) {
    final call = analysis.calls.callAt(e);
    if (call == null) return null;
    for (final function in analysis.calls.targets(call)) {
      final found = _body(function, env.bind(function.node, call));
      if (found != null) return found;
    }
    return null;
  }
}

/// The declared type of [e], when it is one of [types] and means the class of
/// one of [packages].
String? packageTypeOf(
  Analysis analysis,
  Expression e,
  Set<String> types,
  List<String> packages,
) {
  final type = analysis.resolver.typeOf(e)?.name;
  if (type == null || !types.contains(type)) return null;
  final project = analysis.project;
  return project.fromPackage(type, project.unitOf(e), packages) ? type : null;
}
