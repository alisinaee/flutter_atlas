/// Following a name, member or call to the expressions that hold its value.
library;

import 'package:analyzer/dart/ast/ast.dart';

import 'analysis.dart';

const int _maxDepth = 12;

/// Calls [visit] on every expression [e] can stand for: constants, fields,
/// variables, getters and functions of the project are followed, also into
/// other files. Returns `false` when some value cannot be found.
bool followValues(
  Analysis analysis,
  Expression e,
  void Function(Expression value) visit, [
  int depth = 0,
]) {
  if (depth > _maxDepth) return false;
  bool follow(Expression x) => followValues(analysis, x, visit, depth + 1);
  bool all(Iterable<Expression> values) {
    var found = values.isNotEmpty;
    for (final value in values) {
      found = follow(value) && found;
    }
    return found;
  }

  switch (e) {
    case ParenthesizedExpression():
      return follow(e.expression);
    case ConditionalExpression():
      return all([e.thenExpression, e.elseExpression]);
    case SimpleIdentifier():
      return switch (analysis.resolver.lookup(e.name, e)) {
        LocalDeclaration(:final values) => all(values),
        FieldDeclarationRef(:final variable) => all([?variable.initializer]),
        FunctionRef(:final function) => all(returnedExpressions(function.body)),
        _ => false,
      };
    case PrefixedIdentifier():
      return all(_member(analysis, e.prefix, e.identifier.name));
    case PropertyAccess():
      return all(_member(analysis, e.realTarget, e.propertyName.name));
    case MethodInvocation():
      final call = analysis.calls.callAt(e);
      // A construction written without `new` or `const`.
      if (call?.constructed != null) {
        visit(e);
        return true;
      }
      final targets = call == null
          ? const <FunctionInfo>[]
          : analysis.calls.targets(call);
      if (targets.isNotEmpty) {
        return all([for (final f in targets) ...returnedExpressions(f.body)]);
      }
      // `list.toList()`, `map.cast()`: the receiver holds the value.
      final target = e.realTarget;
      if (target != null) return follow(target);
      visit(e);
      return true;
    default:
      visit(e);
      return true;
  }
}

/// The values of `target.name` when it is a field or getter of the project.
List<Expression> _member(Analysis analysis, Expression target, String name) {
  final type =
      target is SimpleIdentifier &&
          analysis.project.classNamed(target.name) != null
      ? target.name
      : analysis.resolver.typeOf(target)?.name;
  if (type == null) return const [];
  return [
    ?analysis.project.field(type, name)?.initializer,
    ...returnedExpressions(analysis.project.method(type, name)?.body),
  ];
}
