/// Finds what a name refers to and what type an expression has.
///
/// Everything is read from syntax. When a type cannot be found the answer is
/// `null`; nothing is guessed.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'known_types.dart';
import 'project.dart';

/// What a simple name refers to at one place in the code.
sealed class Declaration {
  const Declaration();
}

/// A local variable or pattern variable with its possible values.
class LocalDeclaration extends Declaration {
  const LocalDeclaration(this.type, this.values);

  final TypeRef? type;

  /// The initializer and every later assignment.
  final List<Expression> values;
}

/// A parameter of [function], which may be a closure.
class ParameterDeclaration extends Declaration {
  const ParameterDeclaration(this.parameter, this.function);

  final FormalParameter parameter;

  /// The function, method, constructor or closure node.
  final AstNode function;
}

/// A field or top-level variable.
class FieldDeclarationRef extends Declaration {
  const FieldDeclarationRef(this.variable);

  final VariableInfo variable;
}

/// A method, getter or top-level function.
class FunctionRef extends Declaration {
  const FunctionRef(this.function);

  final FunctionInfo function;
}

/// A class, mixin or enum name.
class ClassRef extends Declaration {
  const ClassRef(this.cls);

  final ClassInfo cls;
}

/// Name and type lookups over a [Project].
class Resolver {
  Resolver(this.project);

  final Project project;
  final Map<AstNode, Map<String, List<Expression>>> _assignments = {};
  final Set<AstNode> _typing = {};
  Map<String, TypeRef>? _providers;

  /// Finds [name] as seen from [at].
  Declaration? lookup(String name, AstNode at) {
    final local = _lexical(name, at);
    if (local != null) return local;

    final cls = project.enclosingClass(at);
    if (cls != null) {
      final member = _member(cls, name);
      if (member != null) return member;
    }
    final unit = project.unitOf(at);
    final variable = project.variableNamed(name, unit);
    if (variable != null) return FieldDeclarationRef(variable);
    final function = project.functionNamed(name, unit);
    if (function != null) return FunctionRef(function);
    final type = project.classNamed(name, unit);
    if (type != null) return ClassRef(type);
    return null;
  }

  Declaration? _member(ClassInfo cls, String name) {
    var owner = cls.name;
    final node = cls.node;
    if (node is ExtensionDeclaration) {
      owner = TypeRef.of(node.onClause?.extendedType)?.name ?? owner;
      final own = cls.methods[name];
      if (own != null) return FunctionRef(own);
    }
    final field = project.field(owner, name);
    if (field != null) return FieldDeclarationRef(field);
    // `GetView<C>` and `GetWidget<C>` declare `C controller`.
    final base = cls.superclass;
    if (name == 'controller' &&
        (base?.name == 'GetView' || base?.name == 'GetWidget') &&
        base!.args.isNotEmpty) {
      return LocalDeclaration(base.args.first, const []);
    }
    final method = project.method(owner, name);
    if (method != null) return FunctionRef(method);
    return null;
  }

  Declaration? _lexical(String name, AstNode at) {
    AstNode child = at;
    for (var node = at.parent; node != null; child = node, node = node.parent) {
      final found = _declaredIn(node, child, name);
      if (found != null) return found;
      if (node is ClassMember || node is CompilationUnitMember) break;
    }
    return null;
  }

  Declaration? _declaredIn(AstNode node, AstNode child, String name) {
    List<Statement>? statements;
    if (node is Block) statements = node.statements;
    if (node is SwitchMember) statements = node.statements;
    if (statements != null) {
      for (final statement in statements) {
        if (statement.offset >= child.offset) break;
        final found = _statement(statement, name);
        if (found != null) return found;
      }
    }
    ForLoopParts? loop;
    if (node is ForStatement) loop = node.forLoopParts;
    if (node is ForElement) loop = node.forLoopParts;
    if (loop is ForEachPartsWithDeclaration &&
        loop.loopVariable.name.lexeme == name) {
      return LocalDeclaration(TypeRef.of(loop.loopVariable.type), const []);
    }
    CaseClause? pattern;
    if (node is IfStatement) pattern = node.caseClause;
    if (node is IfElement) pattern = node.caseClause;
    if (pattern != null) {
      final found = _patternVariable(pattern.guardedPattern.pattern, name);
      if (found != null) {
        final subject = node is IfStatement
            ? node.expression
            : (node as IfElement).expression;
        return LocalDeclaration(found.type, [subject]);
      }
    }
    final parameters = switch (node) {
      FunctionExpression f => f.parameters,
      MethodDeclaration m => m.parameters,
      ConstructorDeclaration c => c.parameters,
      _ => null,
    };
    for (final parameter in parameters?.parameters ?? <FormalParameter>[]) {
      if (parameter.name?.lexeme == name) {
        final owner = node is FunctionExpression &&
                node.parent is FunctionDeclaration
            ? node.parent!
            : node;
        return ParameterDeclaration(parameter, owner);
      }
    }
    return null;
  }

  Declaration? _statement(Statement statement, String name) {
    if (statement is VariableDeclarationStatement) {
      for (final variable in statement.variables.variables) {
        if (variable.name.lexeme != name) continue;
        final init = variable.initializer;
        return LocalDeclaration(TypeRef.of(statement.variables.type), [
          ?init,
          ...?_assignmentsIn(statement.parent!)[name],
        ]);
      }
    }
    if (statement is FunctionDeclarationStatement &&
        statement.functionDeclaration.name.lexeme == name) {
      return LocalDeclaration(
        const TypeRef('Function'),
        [statement.functionDeclaration.functionExpression],
      );
    }
    if (statement is PatternVariableDeclarationStatement) {
      final declaration = statement.declaration;
      final found = _patternVariable(declaration.pattern, name);
      if (found != null) {
        return LocalDeclaration(found.type, [declaration.expression]);
      }
    }
    return null;
  }

  ({TypeRef? type})? _patternVariable(DartPattern pattern, String name) {
    final finder = _PatternFinder(name);
    pattern.accept(finder);
    return finder.found == null
        ? null
        : (type: TypeRef.of(finder.found!.type));
  }

  Map<String, List<Expression>> _assignmentsIn(AstNode scope) =>
      _assignments[scope] ??= () {
        final collector = _AssignmentCollector();
        scope.accept(collector);
        return collector.values;
      }();

  /// The type of [expression], or `null` when it cannot be known.
  TypeRef? typeOf(Expression? expression) {
    if (expression == null || !_typing.add(expression)) return null;
    try {
      return _typeOf(expression);
    } finally {
      _typing.remove(expression);
    }
  }

  TypeRef? _typeOf(Expression e) {
    switch (e) {
      case SimpleStringLiteral() || StringInterpolation() || AdjacentStrings():
        return const TypeRef('String');
      case IntegerLiteral():
        return const TypeRef('int');
      case BooleanLiteral():
        return const TypeRef('bool');
      case ListLiteral():
        return const TypeRef('List');
      case SetOrMapLiteral():
        return const TypeRef('Map');
      case ThisExpression():
        final cls = project.enclosingClass(e);
        final node = cls?.node;
        if (node is ExtensionDeclaration) {
          return TypeRef.of(node.onClause?.extendedType);
        }
        return cls == null ? null : TypeRef(cls.name);
      case ParenthesizedExpression():
        return typeOf(e.expression);
      case PostfixExpression():
        return typeOf(e.operand);
      case AsExpression():
        return TypeRef.of(e.type);
      case AwaitExpression():
        return typeOf(e.expression)?.awaited;
      case CascadeExpression():
        return typeOf(e.target);
      case AssignmentExpression():
        return typeOf(e.rightHandSide);
      case ConditionalExpression():
        return typeOf(e.thenExpression) ?? typeOf(e.elseExpression);
      case BinaryExpression():
        if (e.operator.lexeme != '??') return null;
        return typeOf(e.leftOperand) ?? typeOf(e.rightOperand);
      case InstanceCreationExpression():
        final type = e.constructorName.type;
        final prefix = type.importPrefix?.name.lexeme;
        if (prefix != null && project.classNamed(prefix) != null) {
          return TypeRef(prefix);
        }
        return TypeRef.of(type);
      case SimpleIdentifier():
        return _typeOfName(e);
      case PrefixedIdentifier():
        return _typeOfMember(e.prefix, e.identifier.name);
      case PropertyAccess():
        return _typeOfMember(e.realTarget, e.propertyName.name);
      case MethodInvocation():
        return _typeOfInvocation(e);
      case IndexExpression():
        final target = typeOf(e.realTarget);
        return target == null || target.args.isEmpty ? null : target.args.last;
      default:
        return null;
    }
  }

  TypeRef? _typeOfName(SimpleIdentifier e) {
    final declaration = lookup(e.name, e);
    switch (declaration) {
      case LocalDeclaration():
        if (declaration.type != null) return declaration.type;
        for (final value in declaration.values) {
          final type = typeOf(value);
          if (type != null) return type;
        }
        return null;
      case ParameterDeclaration():
        return parameterType(declaration.parameter);
      case FieldDeclarationRef():
        return variableType(declaration.variable);
      case FunctionRef():
        final function = declaration.function;
        return function.isGetter
            ? returnType(function)
            : const TypeRef('Function');
      case ClassRef() || null:
        final global = packageGlobalTypes[e.name];
        return global == null ? null : TypeRef(global);
    }
  }

  /// The declared or initialised type of [variable].
  TypeRef? variableType(VariableInfo variable) =>
      variable.type ?? typeOf(variable.initializer);

  /// The type of a parameter, following `this.x` and `super.x`.
  TypeRef? parameterType(FormalParameter parameter) {
    final declared = TypeRef.of(parameter.type);
    if (declared != null) return declared;
    final built = _builtController(parameter);
    if (built != null) return built;
    final name = parameter.name?.lexeme;
    final cls = project.enclosingClass(parameter);
    if (name == null || cls == null) return null;
    if (parameter is FieldFormalParameter) {
      return cls.fields[name]?.type;
    }
    if (parameter is SuperFormalParameter) {
      return project.field(cls.superclass?.name ?? '', name)?.type;
    }
    return null;
  }

  /// The controller handed to `GetBuilder<C>(builder: (controller) ...)`.
  TypeRef? _builtController(FormalParameter parameter) {
    final closure = parameter.parent?.parent;
    final argument = closure?.parent;
    if (closure is! FunctionExpression ||
        argument is! NamedArgument ||
        argument.name.lexeme != 'builder') {
      return null;
    }
    final widget = argument.parent?.parent;
    final (String?, TypeArgumentList?) built = switch (widget) {
      MethodInvocation() => (widget.methodName.name, widget.typeArguments),
      InstanceCreationExpression() => (
          widget.constructorName.type.name.lexeme,
          widget.constructorName.type.typeArguments,
        ),
      _ => (null, null),
    };
    if (built.$1 != 'GetBuilder' && built.$1 != 'GetX') return null;
    return TypeRef.of(built.$2?.arguments.firstOrNull);
  }

  /// The declared return type of [function], or the type of what it returns.
  TypeRef? returnType(FunctionInfo function) {
    if (function.returnType != null) return function.returnType;
    final body = function.body;
    return body is ExpressionFunctionBody ? typeOf(body.expression) : null;
  }

  TypeRef? _typeOfMember(Expression target, String name) {
    if (target is SimpleIdentifier) {
      final cls = project.classNamed(target.name);
      if (cls != null && lookup(target.name, target) is ClassRef) {
        if (cls.constants.containsKey(name)) return TypeRef(cls.name);
        final field = cls.fields[name];
        if (field != null) return variableType(field);
        final getter = cls.methods[name];
        return getter == null ? null : returnType(getter);
      }
    }
    final type = typeOf(target)?.name ??
        (target is SimpleIdentifier ? target.name : null);
    if (type == null) return null;
    final field = project.field(type, name);
    if (field != null) return variableType(field);
    final getter = project.method(type, name);
    if (getter != null && getter.isGetter) return returnType(getter);
    if (name == 'notifier') return TypeRef(type);
    final known = packageMemberTypes['$type.$name'];
    return known == null ? null : TypeRef(known);
  }

  static const Set<String> _lookupMethods = {
    'read', 'watch', 'get', 'find', 'of', 'maybeOf', 'getIt', 'locator', //
    'sl', 'getAsync', 'call', 'select', 'I', 'instance', 'resolve', //
    'inject',
  };

  TypeRef? _typeOfInvocation(MethodInvocation e) {
    final name = e.methodName.name;
    final target = e.realTarget;
    final typeArgs = e.typeArguments?.arguments;

    if ((name == 'read' || name == 'watch') &&
        target != null &&
        typeArgs == null &&
        e.argumentList.arguments.length == 1) {
      final provided = providerType(
        e.argumentList.arguments.first.argumentExpression,
      );
      if (provided != null) return provided;
    }
    if ((name == 'parse' || name == 'tryParse') &&
        target?.toSource() == 'Uri') {
      return const TypeRef('Uri');
    }
    // `Get.put(CartController())` returns what it is given.
    if (name == 'put' && target?.toSource() == 'Get') {
      final given = e.argumentList.arguments.firstOrNull;
      if (given != null) return typeOf(given.argumentExpression);
    }
    if (typeArgs != null &&
        typeArgs.length == 1 &&
        _lookupMethods.contains(name)) {
      return TypeRef.of(typeArgs.first);
    }

    if (target == null) {
      final declaration = lookup(name, e.methodName);
      switch (declaration) {
        case FunctionRef():
          return returnType(declaration.function);
        case ClassRef():
          return TypeRef(name);
        case FieldDeclarationRef():
          final type = variableType(declaration.variable);
          return type?.name == 'Function' && type!.args.isNotEmpty
              ? type.args.first
              : null;
        case LocalDeclaration(type: final type?) when type.args.isNotEmpty:
          return type.args.first;
        default:
          final global = packageGlobalTypes[name];
          if (global != null) return TypeRef(global);
          return _looksLikeType(name) ? TypeRef(name) : null;
      }
    }

    if (target is SimpleIdentifier) {
      if (project.unitOf(e).prefixes.contains(target.name)) {
        return _looksLikeType(name) ? TypeRef(name) : null;
      }
      final known = packageMemberTypes['${target.name}.$name'];
      if (known != null) return TypeRef(known);
      final cls = project.classNamed(target.name);
      if (cls != null) {
        final method = cls.methods[name];
        if (method != null) return returnType(method);
        if (cls.constructors.containsKey(name)) return TypeRef(cls.name);
      }
    }
    final type = typeOf(target)?.name;
    if (type == null) return null;
    final method = project.method(type, name);
    if (method != null) return returnType(method);
    final known = packageMemberTypes['$type.$name'];
    return known == null ? null : TypeRef(known);
  }

  static bool _looksLikeType(String name) {
    final start = name.startsWith('_') ? 1 : 0;
    return name.length > start &&
        name[start] != name[start].toLowerCase() &&
        name != name.toUpperCase();
  }

  /// The type a Riverpod provider expression gives, e.g. `apiProvider` or
  /// `counterProvider.notifier`.
  TypeRef? providerType(Expression expression) {
    var e = expression;
    var notifier = false;
    while (true) {
      if (e is PrefixedIdentifier &&
          (e.identifier.name == 'notifier' || e.identifier.name == 'future')) {
        notifier = e.identifier.name == 'notifier';
        e = e.prefix;
      } else if (e is MethodInvocation && e.realTarget != null) {
        e = e.realTarget!; // provider(arg).select(...)
      } else if (e is PropertyAccess) {
        notifier = e.propertyName.name == 'notifier';
        e = e.realTarget;
      } else {
        break;
      }
    }
    final name = switch (e) {
      SimpleIdentifier() => e.name,
      MethodInvocation(realTarget: null) => e.methodName.name,
      _ => null,
    };
    if (name == null) return null;
    final table = _providers ??= _findProviders();
    return (notifier ? table['$name.notifier'] : null) ?? table[name];
  }

  Map<String, TypeRef> _findProviders() {
    final table = <String, TypeRef>{};
    for (final list in project.variables.values) {
      for (final variable in list) {
        final init = variable.initializer;
        if (init != null) _provider(variable.name, init, table);
      }
    }
    // riverpod_generator: `@riverpod` functions and classes.
    String providerName(String name) =>
        '${name[0].toLowerCase()}${name.substring(1)}Provider';
    for (final list in project.functions.values) {
      for (final function in list) {
        final generated = function.metadata
            .any((a) => a.name.name.toLowerCase() == 'riverpod');
        final type = function.returnType?.awaited;
        if (generated && type != null) {
          table[providerName(function.name)] = type;
        }
      }
    }
    for (final cls in project.allClasses) {
      if (cls.annotation('riverpod') == null &&
          cls.annotation('Riverpod') == null) {
        continue;
      }
      final name = providerName(cls.name);
      table['$name.notifier'] = TypeRef(cls.name);
      final state = cls.methods['build']?.returnType?.awaited;
      if (state != null) table[name] = state;
    }
    return table;
  }

  void _provider(String name, Expression init, Map<String, TypeRef> table) {
    var source = init.toSource();
    if (!RegExp(r'^\w*Provider\b').hasMatch(source)) return;
    List<TypeAnnotation>? typeArgs;
    ArgumentList? arguments;
    if (init is MethodInvocation) {
      typeArgs = init.typeArguments?.arguments;
      arguments = init.argumentList;
    } else if (init is FunctionExpressionInvocation) {
      typeArgs = init.typeArguments?.arguments;
      arguments = init.argumentList;
    } else if (init is InstanceCreationExpression) {
      typeArgs = init.constructorName.type.typeArguments?.arguments;
      arguments = init.argumentList;
    }
    TypeRef? created;
    final first = arguments?.arguments.firstOrNull?.argumentExpression;
    if (first is FunctionExpression) {
      final body = first.body;
      if (body is ExpressionFunctionBody) {
        created = typeOf(body.expression);
      } else if (body is BlockFunctionBody) {
        for (final s in body.block.statements.reversed) {
          if (s is ReturnStatement) {
            created = typeOf(s.expression);
            break;
          }
        }
      }
    } else if (first is PrefixedIdentifier && first.identifier.name == 'new') {
      created = TypeRef(first.prefix.name);
    }
    if (typeArgs != null && typeArgs.isNotEmpty) {
      final declared = TypeRef.of(typeArgs.first);
      if (declared != null) {
        table[name] = declared;
        table['$name.notifier'] = declared;
        if (typeArgs.length > 1 && source.contains('Notifier')) {
          table[name] = TypeRef.of(typeArgs[1]) ?? declared;
        }
        return;
      }
    }
    if (created != null) {
      table[name] = created;
      table['$name.notifier'] = created;
    }
  }
}

class _PatternFinder extends RecursiveAstVisitor<void> {
  _PatternFinder(this.name);

  final String name;
  DeclaredVariablePattern? found;

  @override
  void visitDeclaredVariablePattern(DeclaredVariablePattern node) {
    if (node.name.lexeme == name) found = node;
    super.visitDeclaredVariablePattern(node);
  }
}

class _AssignmentCollector extends RecursiveAstVisitor<void> {
  final Map<String, List<Expression>> values = {};

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final left = node.leftHandSide;
    if (left is SimpleIdentifier) {
      (values[left.name] ??= []).add(node.rightHandSide);
    }
    super.visitAssignmentExpression(node);
  }
}
