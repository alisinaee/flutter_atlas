/// Every call of a project, with the declarations it can reach.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'project.dart';
import 'resolver.dart';

/// One call or construction.
class Call {
  Call({
    required this.node,
    required this.name,
    required this.target,
    required this.arguments,
    required this.unit,
    this.constructed,
    this.typeArguments,
  });

  /// The invocation node.
  final Expression node;

  /// Method or function name; for a construction, the constructor name or ''.
  final String name;

  /// Receiver expression, if any. Import prefixes are not receivers.
  final Expression? target;
  final ArgumentList arguments;
  final SourceUnit unit;

  /// The class name, when this call creates an object.
  final String? constructed;
  final TypeArgumentList? typeArguments;

  int get line => unit.lineOf(node);

  /// The argument called [label].
  Expression? named(String label) {
    for (final a in arguments.arguments) {
      if (a is NamedArgument && a.name.lexeme == label) {
        return a.argumentExpression;
      }
    }
    return null;
  }

  /// Positional arguments in order.
  List<Expression> get positional => [
    for (final a in arguments.arguments)
      if (a is! NamedArgument) a.argumentExpression,
  ];

  /// The positional argument at [index], if given.
  Expression? at(int index) {
    final all = positional;
    return index < all.length ? all[index] : null;
  }

  /// `name`, `Class` or `Class.name`, as written.
  String get label => constructed == null
      ? name
      : (name.isEmpty ? constructed! : '$constructed.$name');
}

final RegExp _typeName = RegExp(r'^_?[A-Z]\w*[a-z]\w*$');

/// The calls of a project and who calls what.
class CallIndex {
  CallIndex(this.project, this.resolver) {
    for (final unit in project.units) {
      final collector = _Collector(this, unit);
      unit.unit.accept(collector);
    }
  }

  final Project project;
  final Resolver resolver;

  /// Every call in source order, file by file.
  final List<Call> calls = [];
  final Map<String, List<Call>> _byName = {};
  final Map<String, List<Call>> _byClass = {};
  final Map<AstNode, List<Call>> _callers = {};
  final Map<Expression, Call> _byNode = {};
  final Map<Call, List<FunctionInfo>> _targets = {};

  /// Property reads written `target.name`.
  final List<({Expression node, Expression target, String name})> memberReads =
      [];

  /// The record of the call written at [node].
  Call? callAt(Expression node) => _byNode[node];

  /// Calls that create [className].
  List<Call> constructionsOf(String className) =>
      _byClass[className] ?? const [];

  /// Calls of any method or function called [name].
  List<Call> named(String name) => _byName[name] ?? const [];

  void _add(Call call) {
    calls.add(call);
    _byNode[call.node] = call;
    if (call.constructed != null) {
      (_byClass[call.constructed!] ??= []).add(call);
    } else {
      (_byName[call.name] ??= []).add(call);
    }
  }

  /// The project declarations [call] may run.
  List<FunctionInfo> targets(Call call) => _targets[call] ??= _resolve(call);

  List<FunctionInfo> _resolve(Call call) {
    final constructed = call.constructed;
    if (constructed != null) {
      final ctor = project
          .classNamed(constructed, call.unit)
          ?.constructors[call.name];
      return [?ctor];
    }
    final node = call.node;
    // `list..add(x)` runs on the cascade's target, not on anything in scope.
    final target =
        call.target ??
        (node is MethodInvocation && node.isCascaded ? node.realTarget : null);
    if (target == null) {
      final declaration = resolver.lookup(call.name, call.node);
      if (declaration is! FunctionRef) return const [];
      // `http.get(..)` behind an import prefix is never a method of the class.
      if (node is MethodInvocation &&
          node.target != null &&
          declaration.function.owner != null) {
        return const [];
      }
      return _withOverrides(declaration.function);
    }
    if (target is SuperExpression) {
      final cls = project.enclosingClass(call.node);
      final parent = cls?.superclass?.name;
      final found = parent == null ? null : project.method(parent, call.name);
      return [?found];
    }
    if (target is SimpleIdentifier) {
      final cls = project.classNamed(target.name);
      if (cls != null && resolver.lookup(target.name, target) is ClassRef) {
        final found = cls.methods[call.name];
        return [?found];
      }
    }
    final type = resolver.typeOf(target)?.name;
    if (type != null) {
      final found = project.method(type, call.name);
      if (found != null) return _withOverrides(found);
      return const [];
    }
    // An unknown receiver is never matched by name: `list.join()` must not
    // become a call to a project method that happens to be called `join`.
    return const [];
  }

  /// [function] and, when it is a member, the overrides in subclasses: the
  /// receiver's static type allows any of them.
  List<FunctionInfo> _withOverrides(FunctionInfo function) {
    final owner = function.owner;
    if (owner == null || function.isStatic || function.extensionOn != null) {
      return [function];
    }
    return [
      function,
      for (final sub in project.subtypesOf(owner.name))
        ?sub.methods[function.name],
    ];
  }

  /// Calls that run the function declared by [declaration].
  List<Call> callersOf(AstNode declaration) =>
      _callers[declaration] ??= _findCallers(declaration);

  List<Call> _findCallers(AstNode declaration) {
    final function = project.functionAt(declaration);
    if (function == null) return const [];
    final owner = function.owner;
    if (declaration is ConstructorDeclaration ||
        declaration is PrimaryConstructorDeclaration) {
      return [
        for (final call in constructionsOf(owner!.name))
          if (targets(call).contains(function)) call,
      ];
    }
    return [
      for (final call in named(function.name))
        if (targets(call).contains(function)) call,
    ];
  }
}

class _Collector extends RecursiveAstVisitor<void> {
  _Collector(this.index, this.unit);

  final CallIndex index;
  final SourceUnit unit;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    index._add(_call(node));
    super.visitMethodInvocation(node);
  }

  Call _call(MethodInvocation node) {
    final project = index.project;
    var target = node.realTarget;
    final name = node.methodName.name;
    var prefixed = false;
    if (target is SimpleIdentifier && unit.prefixes.contains(target.name)) {
      target = null;
      prefixed = true;
    }
    String? constructed;
    var member = name;
    if (target == null &&
        _typeName.hasMatch(name) &&
        project.functionNamed(name) == null) {
      constructed = name;
      member = '';
    } else if (target is SimpleIdentifier &&
        _typeName.hasMatch(target.name) &&
        project.classNamed(target.name)?.constructors[name] != null) {
      constructed = target.name;
      target = null;
    }
    return Call(
      node: node,
      name: member,
      target: prefixed ? null : target,
      arguments: node.argumentList,
      unit: unit,
      constructed: constructed,
      typeArguments: node.typeArguments,
    );
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final type = node.constructorName.type;
    var className = type.name.lexeme;
    var name = node.constructorName.name?.name ?? '';
    final prefix = type.importPrefix?.name.lexeme;
    if (prefix != null && !unit.prefixes.contains(prefix)) {
      name = className;
      className = prefix;
    }
    index._add(
      Call(
        node: node,
        name: name,
        target: null,
        arguments: node.argumentList,
        unit: unit,
        constructed: className,
        typeArguments: type.typeArguments,
      ),
    );
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    index.memberReads.add((
      node: node,
      target: node.prefix,
      name: node.identifier.name,
    ));
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    index.memberReads.add((
      node: node,
      target: node.realTarget,
      name: node.propertyName.name,
    ));
    super.visitPropertyAccess(node);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    index._add(
      Call(
        node: node,
        name: 'call',
        target: node.function,
        arguments: node.argumentList,
        unit: unit,
        typeArguments: node.typeArguments,
      ),
    );
    super.visitFunctionExpressionInvocation(node);
  }
}
