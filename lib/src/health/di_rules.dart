import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../atlas.dart';
import 'context.dart';
import 'health.dart';

/// Reports `get_it` service lookups for types that are never registered.
class ServiceNotRegisteredRule extends Rule {
  const ServiceNotRegisteredRule();

  @override
  String get id => 'service-not-registered';

  @override
  String get summary =>
      'Code resolves a service from get_it that is never registered anywhere in the app.';

  /// Marks a registration whose type could not be resolved.
  static const String _unknownRegistration = '?';

  static const Set<String> _registerMethods = {
    'registerSingleton',
    'registerLazySingleton',
    'registerFactory',
    'registerFactoryParam',
    'registerFactoryAsync',
    'registerSingletonAsync',
    'registerLazySingletonAsync',
    'registerSingletonWithDependencies',
    'registerCachedFactory',
    'registerCachedFactoryParam',
    'registerCachedFactoryAsync',
  };

  @override
  Iterable<Finding> run(RuleContext context) {
    // Skip if the project uses injectable code generation (registrations live
    // in skipped `.config.dart` generated files).
    if (_usesInjectableCodegen(context)) return const [];

    final getItAliases = _findGetItAliases(context);
    if (getItAliases.isEmpty) return const [];

    final registered = <String>{};
    final lookups = <String, List<Evidence>>{};
    final guardedTypes = <String>{};
    final lookupMembers = <String, _Member>{};

    for (final file in context.ir) {
      final filePath = asString(file['f']) ?? '';

      // Prefer AST when source is on disk for accurate type inference of
      // `sl<Foo>()`, `sl.get<Foo>()`, and `sl.registerSingleton(Foo())`.
      final parsed = context.parseFile(filePath);
      if (parsed != null) {
        final visitor = _GetItAstVisitor(
          context: context,
          filePath: filePath,
          lineInfo: parsed.lineInfo,
          aliases: getItAliases,
          registered: registered,
          lookups: lookups,
          guardedTypes: guardedTypes,
          lookupMembers: lookupMembers,
        );
        parsed.unit.accept(visitor);
      } else {
        _scanFileIr(
          context,
          file,
          filePath,
          getItAliases,
          registered,
          lookups,
          guardedTypes,
          lookupMembers,
        );
      }
    }

    // Only report if we actually saw at least one get_it registration in the
    // project; otherwise DI may happen in generated or external code.
    // A registration whose type cannot be read could cover any lookup.
    if (registered.isEmpty || registered.contains(_unknownRegistration)) {
      return const [];
    }

    final usage = _IdentifierUsageIndex.build(context);
    final findings = <Finding>[];
    for (final entry in lookups.entries) {
      final type = entry.key;
      if (registered.contains(type) || guardedTypes.contains(type)) continue;

      // A lookup inside a member that nothing calls never runs.
      final reachable = [
        for (final ev in entry.value)
          if (!_isNeverCalled(lookupMembers['${ev.file}:${ev.line}'], usage))
            ev,
      ];
      final evidence = dedupeEvidence(reachable);
      if (evidence.isEmpty) continue;
      findings.add(
        Finding(
          rule: id,
          severity: Severity.risk,
          title: '$type is requested from get_it but never registered',
          detail:
              'The app resolves $type from get_it, but no matching '
              'registration for $type was found, so lookup will throw at runtime.',
          evidence: evidence,
          fix: 'Register $type with get_it before it is requested.',
        ),
      );
    }
    return findings;
  }

  /// True when nothing in the project refers to [member] outside its own
  /// declaration. Unknown usage (no sources on disk) counts as called.
  static bool _isNeverCalled(_Member? member, _IdentifierUsageIndex? usage) {
    if (member == null || usage == null) return false;
    return !usage.isReferenced(member);
  }

  bool _usesInjectableCodegen(RuleContext context) {
    for (final pkg in context.packages) {
      final name = asString(pkg['n']);
      if (name == 'injectable' || name == 'injectable_generator') return true;
    }
    for (final file in context.ir) {
      for (final imp in asStringList(file['imports'])) {
        if (imp.contains('package:injectable/') ||
            imp.endsWith('.config.dart')) {
          return true;
        }
      }
      for (final cls in asMapList(file['classes'])) {
        for (final an in asStringList(cls['an'])) {
          if (an == 'injectable' ||
              an == 'singleton' ||
              an == 'lazySingleton' ||
              an == 'Singleton' ||
              an == 'LazySingleton' ||
              an == 'Injectable') {
            return true;
          }
        }
      }
    }
    return false;
  }

  Set<String> _findGetItAliases(RuleContext context) {
    final aliases = <String>{'GetIt.I', 'GetIt.instance'};
    var sawGetIt = false;

    for (final file in context.ir) {
      for (final imp in asStringList(file['imports'])) {
        if (imp.startsWith('package:get_it/')) {
          sawGetIt = true;
          break;
        }
      }
      for (final v in asMapList(file['vars'])) {
        final name = asString(v['n']);
        final src = asString(v['src']) ?? '';
        final type = asString(v['t']) ?? '';
        if (name != null &&
            (src.contains('GetIt.instance') ||
                src.contains('GetIt.I') ||
                src.contains('GetIt.asNewInstance') ||
                type == 'GetIt')) {
          aliases.add(name);
          sawGetIt = true;
        }
      }
      // Also check top-level getters like `GetIt get getIt => GetIt.instance;`
      for (final fn in asMapList(file['funcs'])) {
        final name = asString(fn['n']);
        final ret = asString(fn['ret']) ?? '';
        if (name != null && ret == 'GetIt') {
          aliases.add(name);
          sawGetIt = true;
        }
      }
      // Check classes with `GetIt` fields (e.g. `final sl = GetIt.instance`).
      for (final cls in asMapList(file['classes'])) {
        final fields = asMap(cls['fields']);
        if (fields != null) {
          for (final entry in fields.entries) {
            final v = asString(entry.value) ?? '';
            if (v == 'GetIt' || v.contains('GetIt.')) {
              aliases.add(entry.key);
              sawGetIt = true;
            }
          }
        }
      }
    }

    return sawGetIt ? aliases : const {};
  }

  void _scanFileIr(
    RuleContext context,
    Map<String, Object?> file,
    String filePath,
    Set<String> aliases,
    Set<String> registered,
    Map<String, List<Evidence>> lookups,
    Set<String> guardedTypes,
    Map<String, _Member> lookupMembers,
  ) {
    void scanOps(
      List<Map<String, Object?>> ops, {
      String? member,
      String? owner,
    }) {
      for (final op in ops) {
        final name = asString(op['n']) ?? '';
        final target = asString(op['t']) ?? '';
        final typeArgs = asString(op['ta']) ?? '';
        final line = asInt(op['l']) ?? 1;

        final targetIsGetIt = aliases.contains(target);
        final callIsGetIt = aliases.contains(name) && target.isEmpty;

        if (targetIsGetIt && _registerMethods.contains(name)) {
          final regType = _extractRegisteredTypeFromIr(op);
          registered.add(regType ?? _unknownRegistration);
        } else if (targetIsGetIt && name == 'isRegistered') {
          final t = _firstBaseTypeArg(typeArgs);
          if (t != null) guardedTypes.add(t);
        } else if ((targetIsGetIt && (name == 'get' || name == 'call')) ||
            callIsGetIt) {
          final t = _firstBaseTypeArg(typeArgs);
          if (t != null && _isConcreteTypeName(t)) {
            final cond = asString(op['if']) ?? '';
            if (cond.contains('isRegistered')) {
              guardedTypes.add(t);
            } else {
              (lookups[t] ??= []).add(Evidence(filePath, line));
              if (member != null) {
                lookupMembers['$filePath:$line'] = _Member(owner, member);
              }
            }
          }
        }
      }
    }

    for (final cls in asMapList(file['classes'])) {
      for (final m in asMapList(cls['m'])) {
        final isOverride = asStringList(m['an']).contains('override');
        scanOps(
          asMapList(m['ops']),
          member: isOverride ? null : asString(m['n']),
          owner: asString(cls['n']),
        );
      }
    }
    for (final fn in asMapList(file['funcs'])) {
      final name = asString(fn['n']);
      scanOps(asMapList(fn['ops']), member: name == 'main' ? null : name);
    }
  }

  String? _extractRegisteredTypeFromIr(Map<String, Object?> op) {
    final explicit = _firstBaseTypeArg(asString(op['ta']) ?? '');
    if (explicit != null) return explicit;
    final posArgs = asStringList(op['pa']);
    if (posArgs.isEmpty) return null;
    final first = posArgs.first.trim();
    final match = RegExp(
      r'(?:=>\s*)?(?:const\s+)?([A-Z]\w*)(?:\.\w+)?\s*\(',
    ).firstMatch(first);
    return match?.group(1);
  }

  static String? _firstBaseTypeArg(String typeArgs) {
    final args = splitGenericArgs(typeArgs);
    if (args.isEmpty) return null;
    return baseTypeName(args.first);
  }

  static bool _isConcreteTypeName(String name) =>
      name.length > 1 && RegExp(r'^[A-Z]').hasMatch(name);
}

class _GetItAstVisitor extends RecursiveAstVisitor<void> {
  _GetItAstVisitor({
    required this.context,
    required this.filePath,
    required this.lineInfo,
    required this.aliases,
    required this.registered,
    required this.lookups,
    required this.guardedTypes,
    required this.lookupMembers,
  });

  final RuleContext context;
  final String filePath;
  final dynamic lineInfo;
  final Set<String> aliases;
  final Set<String> registered;
  final Map<String, List<Evidence>> lookups;
  final Set<String> guardedTypes;
  final Map<String, _Member> lookupMembers;

  int _line(AstNode node) =>
      (lineInfo.getLocation(node.offset).lineNumber as int);

  bool _isGetItExpr(Expression? expr) {
    if (expr == null) return false;
    final src = expr.toSource().trim();
    return aliases.contains(src);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    final target = node.realTarget;

    if (target == null && aliases.contains(name)) {
      // `sl<Foo>()` parsed as MethodInvocation with null target.
      _recordLookup(node.typeArguments, node);
    } else if (_isGetItExpr(target)) {
      if (ServiceNotRegisteredRule._registerMethods.contains(name)) {
        _recordRegistration(node);
      } else if (name == 'isRegistered') {
        final t = _firstTypeArg(node.typeArguments);
        if (t != null) guardedTypes.add(t);
      } else if (name == 'get' || name == 'getAsync' || name == 'call') {
        _recordLookup(node.typeArguments, node);
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitFunctionExpressionInvocation(FunctionExpressionInvocation node) {
    if (_isGetItExpr(node.function)) {
      _recordLookup(node.typeArguments, node);
    }
    super.visitFunctionExpressionInvocation(node);
  }

  void _recordRegistration(MethodInvocation node) {
    var type = _firstTypeArg(node.typeArguments);
    if (type != null && _isTypeParameterInScope(node, type)) type = null;
    if (type == null && node.argumentList.arguments.isNotEmpty) {
      final arg = node.argumentList.arguments.first.argumentExpression;
      type = _inferRegisteredExprType(arg);
    }
    registered.add(type ?? ServiceNotRegisteredRule._unknownRegistration);
  }

  String? _inferRegisteredExprType(Expression expr) {
    if (expr is FunctionExpression) {
      final body = expr.body;
      if (body is ExpressionFunctionBody) {
        return _inferRegisteredExprType(body.expression);
      }
      if (body is BlockFunctionBody) {
        for (final stmt in body.block.statements) {
          if (stmt is ReturnStatement && stmt.expression != null) {
            return _inferRegisteredExprType(stmt.expression!);
          }
        }
      }
    }
    if (expr is AwaitExpression) {
      return _inferRegisteredExprType(expr.expression);
    }
    if (expr is InstanceCreationExpression) {
      return baseTypeName(expr.constructorName.type.toSource());
    }
    if (expr is MethodInvocation) {
      final name = expr.methodName.name;
      if (RegExp(r'^[A-Z]').hasMatch(name) && expr.target == null) {
        return name;
      }
      final target = expr.target?.toSource();
      if (target != null && RegExp(r'^[A-Z]\w*$').hasMatch(target)) {
        return target;
      }
      // `http.Client()`: a constructor behind an import prefix.
      if (RegExp(r'^[A-Z]').hasMatch(name)) return name;
    }
    if (expr is SimpleIdentifier) {
      // Look up local variable declaration in enclosing block.
      AstNode? current = expr.parent;
      while (current != null) {
        if (current is Block) {
          for (final stmt in current.statements) {
            if (stmt is VariableDeclarationStatement) {
              final declaredType = stmt.variables.type?.toSource();
              for (final v in stmt.variables.variables) {
                if (v.name.lexeme == expr.name) {
                  if (declaredType != null) return baseTypeName(declaredType);
                  if (v.initializer != null) {
                    return _inferRegisteredExprType(v.initializer!);
                  }
                }
              }
            }
          }
        }
        current = current.parent;
      }
    }
    return null;
  }

  void _recordLookup(TypeArgumentList? typeArgs, AstNode node) {
    final t = _firstTypeArg(typeArgs);
    if (t == null || !ServiceNotRegisteredRule._isConcreteTypeName(t)) return;
    // Skip generic type parameters (e.g. `T` declared on an enclosing method/class).
    if (_isTypeParameterInScope(node, t)) return;
    final line = _line(node);
    (lookups[t] ??= []).add(Evidence(filePath, line));
    final member = _enclosingMember(node);
    if (member != null) lookupMembers['$filePath:$line'] = member;
  }

  /// Name of the enclosing method or function that could be called by name,
  /// or null for overrides, `main`, constructors and field initializers.
  _Member? _enclosingMember(AstNode node) {
    for (AstNode? n = node.parent; n != null; n = n.parent) {
      if (n is MethodDeclaration) {
        final isOverride = n.metadata.any((a) => a.name.name == 'override');
        if (isOverride) return null;
        return _Member(_ownerClassName(n), n.name.lexeme);
      }
      if (n is FunctionDeclaration) {
        final name = n.name.lexeme;
        return name == 'main' ? null : _Member(null, name);
      }
      if (n is ConstructorDeclaration || n is FieldDeclaration) return null;
    }
    return null;
  }

  bool _isTypeParameterInScope(AstNode node, String name) {
    AstNode? current = node.parent;
    while (current != null) {
      TypeParameterList? params;
      if (current is MethodDeclaration) params = current.typeParameters;
      if (current is FunctionDeclaration) {
        params = current.functionExpression.typeParameters;
      }
      if (current is ClassDeclaration) {
        final np = current.namePart;
        params = np.typeParameters;
      }
      if (params != null) {
        for (final tp in params.typeParameters) {
          if (tp.name.lexeme == name) return true;
        }
      }
      current = current.parent;
    }
    return false;
  }

  String? _firstTypeArg(TypeArgumentList? list) {
    if (list == null || list.arguments.isEmpty) return null;
    return baseTypeName(list.arguments.first.toSource());
  }
}

String? _ownerClassName(AstNode node) {
  for (AstNode? n = node.parent; n != null; n = n.parent) {
    if (n is ClassDeclaration) return n.namePart.typeName.lexeme;
  }
  return null;
}

/// A named method, getter or function, with its declaring class if any.
class _Member {
  const _Member(this.owner, this.name);

  final String? owner;
  final String name;
}

/// Every identifier use in the project, grouped by enclosing class.
class _IdentifierUsageIndex {
  _IdentifierUsageIndex._();

  /// identifier name -> enclosing class names (null for top level), one per use.
  final Map<String, List<String?>> _uses = {};

  /// identifier name -> classes that declare a member with that name.
  final Map<String, Set<String>> _declaredIn = {};

  /// Builds the index from sources on disk, or returns null if any is missing.
  static _IdentifierUsageIndex? build(RuleContext context) {
    final index = _IdentifierUsageIndex._();
    for (final file in context.ir) {
      final parsed = context.parseFile(asString(file['f']) ?? '');
      if (parsed == null) return null;
      parsed.unit.accept(_IndexVisitor(index));
    }
    return index;
  }

  /// Whether [member] is used somewhere other than its declaration.
  ///
  /// Uses inside another class that declares its own member of the same name
  /// refer to that member and are ignored.
  bool isReferenced(_Member member) {
    for (final user in _uses[member.name] ?? const <String?>[]) {
      final ownMember = user != null && user != member.owner;
      if (ownMember && (_declaredIn[member.name]?.contains(user) ?? false)) {
        continue;
      }
      return true;
    }
    return false;
  }
}

class _IndexVisitor extends RecursiveAstVisitor<void> {
  _IndexVisitor(this._index);

  final _IdentifierUsageIndex _index;

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    final owner = _ownerClassName(node);
    if (owner != null) {
      (_index._declaredIn[node.name.lexeme] ??= {}).add(owner);
    }
    super.visitMethodDeclaration(node);
  }

  @override
  void visitVariableDeclaration(VariableDeclaration node) {
    final owner = _ownerClassName(node);
    if (owner != null) {
      (_index._declaredIn[node.name.lexeme] ??= {}).add(owner);
    }
    super.visitVariableDeclaration(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!node.inDeclarationContext()) {
      (_index._uses[node.name] ??= []).add(_ownerClassName(node));
    }
    super.visitSimpleIdentifier(node);
  }
}
