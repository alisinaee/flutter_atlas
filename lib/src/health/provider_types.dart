import 'package:analyzer/dart/ast/ast.dart';

import 'context.dart';

/// The type a provider created at [node] supplies, or null when the source does
/// not say it outright.
String? providedType(
  AstNode node, {
  required List<String> typeArgs,
  required bool isProxy,
  required bool isWrapping,
  required Expression? value,
}) {
  String? type;
  if (typeArgs.isNotEmpty) {
    type = baseTypeName(isProxy ? typeArgs.last : typeArgs.first);
  } else if (!isProxy && !isWrapping && value != null) {
    type = _typeOf(value, node, 0);
  }
  if (type == null || type == 'dynamic' || type == 'Object') return null;
  return _isTypeParameter(node, type) ? null : type;
}

String? _typeOf(Expression expr, AstNode scope, int depth) {
  if (depth > 4) return null;
  String? next(Expression e) => _typeOf(e, scope, depth + 1);

  if (expr is ParenthesizedExpression) return next(expr.expression);
  if (expr is PostfixExpression) return next(expr.operand);
  if (expr is CascadeExpression) return next(expr.target);
  if (expr is InstanceCreationExpression) {
    return baseTypeName(expr.constructorName.type.toSource());
  }
  if (expr is MethodInvocation) return _typeOfCall(expr);
  if (expr is FunctionExpression) {
    final body = expr.body;
    if (body is ExpressionFunctionBody) {
      return _typeOf(body.expression, body, depth + 1);
    }
    if (body is BlockFunctionBody && body.block.statements.isNotEmpty) {
      final last = body.block.statements.last;
      if (last is ReturnStatement && last.expression != null) {
        return _typeOf(last.expression!, last, depth + 1);
      }
    }
    return null;
  }
  if (expr is SimpleIdentifier) return _declaredType(expr.name, scope, depth);
  if (expr is PropertyAccess && expr.target is ThisExpression) {
    return _declaredType(expr.propertyName.name, scope, depth);
  }
  if (expr is PrefixedIdentifier && expr.prefix.name == 'widget') {
    return _widgetFieldType(expr.identifier.name, scope);
  }
  return null;
}

/// `Foo()`, `Foo.create()`, `prefix.Foo()` or a locator call like `sl<Foo>()`.
String? _typeOfCall(MethodInvocation call) {
  final types = call.typeArguments?.arguments;
  if (types != null && types.length == 1) {
    return baseTypeName(types.first.toSource());
  }
  final capital = RegExp('^_?[A-Z]');
  final name = call.methodName.name;
  if (capital.hasMatch(name)) return name;
  final target = call.target;
  if (target is SimpleIdentifier && capital.hasMatch(target.name)) {
    return target.name;
  }
  return null;
}

/// The declared or constructed type of the variable [name] visible at [scope].
String? _declaredType(String name, AstNode scope, int depth) {
  String? fromList(VariableDeclarationList list) {
    for (final v in list.variables) {
      if (v.name.lexeme != name) continue;
      final declared = list.type?.toSource();
      if (declared != null) return baseTypeName(declared);
      final initializer = v.initializer;
      return initializer == null ? null : _typeOf(initializer, list, depth + 1);
    }
    return null;
  }

  for (AstNode? n = scope; n != null; n = n.parent) {
    if (n is Block) {
      for (final statement in n.statements) {
        if (statement is VariableDeclarationStatement &&
            _declares(statement.variables, name)) {
          return fromList(statement.variables);
        }
      }
    }
    final parameters = _parametersOf(n);
    for (final parameter in parameters?.parameters ?? <FormalParameter>[]) {
      if (parameter.name?.lexeme != name) continue;
      if (parameter is RegularFormalParameter) {
        return baseTypeName(parameter.type?.toSource());
      }
    }
    if (n is ClassDeclaration) {
      final list = _field(n, name);
      if (list != null) return fromList(list);
    }
    if (n is CompilationUnit) {
      for (final member in n.declarations) {
        if (member is TopLevelVariableDeclaration &&
            _declares(member.variables, name)) {
          return fromList(member.variables);
        }
      }
    }
  }
  return null;
}

bool _declares(VariableDeclarationList list, String name) =>
    list.variables.any((v) => v.name.lexeme == name);

FormalParameterList? _parametersOf(AstNode node) {
  if (node is MethodDeclaration) return node.parameters;
  if (node is FunctionExpression) return node.parameters;
  if (node is ConstructorDeclaration) return node.parameters;
  return null;
}

VariableDeclarationList? _field(ClassDeclaration cls, String name) {
  final body = cls.body;
  if (body is! BlockClassBody) return null;
  for (final member in body.members) {
    if (member is FieldDeclaration && _declares(member.fields, name)) {
      return member.fields;
    }
  }
  return null;
}

/// `widget.name` inside a `State<W>` whose widget class is in the same file.
String? _widgetFieldType(String name, AstNode scope) {
  final state = scope.thisOrAncestorOfType<ClassDeclaration>();
  final unit = scope.thisOrAncestorOfType<CompilationUnit>();
  final base = state?.extendsClause?.superclass.toSource() ?? '';
  final widget = RegExp(r'State<(\w+)>$').firstMatch(base)?.group(1);
  if (widget == null || unit == null) return null;
  for (final member in unit.declarations) {
    if (member is ClassDeclaration &&
        member.namePart.typeName.lexeme == widget) {
      return baseTypeName(_field(member, name)?.type?.toSource());
    }
  }
  return null;
}

bool _isTypeParameter(AstNode node, String name) {
  for (AstNode? n = node.parent; n != null; n = n.parent) {
    TypeParameterList? parameters;
    if (n is MethodDeclaration) parameters = n.typeParameters;
    if (n is FunctionDeclaration) {
      parameters = n.functionExpression.typeParameters;
    }
    if (n is ClassDeclaration) parameters = n.namePart.typeParameters;
    if (parameters?.typeParameters.any((t) => t.name.lexeme == name) ?? false) {
      return true;
    }
  }
  return false;
}
