import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../atlas.dart';
import 'context.dart';
import 'health.dart';

/// Reports navigation calls to a route that casts its argument to a non-nullable
/// type without passing any argument.
class RouteMissingArgumentRule extends Rule {
  const RouteMissingArgumentRule();

  @override
  String get id => 'route-missing-argument';

  @override
  String get summary =>
      'A screen route casts its argument to a non-nullable type, but a caller navigates without passing one.';

  @override
  Iterable<Finding> run(RuleContext context) {
    final missingByScreen = <String, List<Evidence>>{};
    final expectedByScreen = <String, String>{};

    for (final edge in context.edges) {
      final targetId = asString(edge['b']);
      if (targetId == null) continue;
      final screen = context.screenById[targetId];
      if (screen == null) continue;

      final expectedArg = asString(screen['arg'])?.trim();
      if (expectedArg == null ||
          expectedArg.isEmpty ||
          expectedArg.endsWith('?')) {
        continue;
      }

      // Only named-route navigations pass arguments via RouteSettings.arguments.
      final how = asString(edge['how']);
      if (how != null &&
          !how.contains('Named') &&
          how != 'go' &&
          how != 'push') {
        continue;
      }

      final passedArg = asString(edge['arg'])?.trim();
      if (passedArg != null && passedArg.isNotEmpty) continue;

      final file = asString(edge['f']);
      final line = asInt(edge['l']);
      if (file == null || line == null || line < 1) continue;

      expectedByScreen[targetId] = expectedArg;
      (missingByScreen[targetId] ??= []).add(Evidence(file, line));
    }

    final findings = <Finding>[];
    for (final entry in missingByScreen.entries) {
      final screenId = entry.key;
      final expected = expectedByScreen[screenId]!;
      final evidence = dedupeEvidence(entry.value);
      final callCount = evidence.length;
      findings.add(
        Finding(
          rule: id,
          severity: Severity.bug,
          title: '$screenId opens without the $expected argument it requires',
          detail:
              'The route for $screenId casts its argument to $expected, '
              'but $callCount navigation ${callCount == 1 ? 'call sends' : 'calls send'} '
              'no argument, which throws a type error at runtime.',
          evidence: evidence,
          fix:
              'Pass a $expected value in the route arguments at each call site.',
        ),
      );
    }
    return findings;
  }
}

/// Reports navigation calls that pass an argument whose statically resolved type
/// is incompatible with the type expected by the target route.
class RouteArgumentTypeRule extends Rule {
  const RouteArgumentTypeRule();

  @override
  String get id => 'route-argument-type';

  @override
  String get summary =>
      'A navigation call passes an argument whose static type does not match the target route cast.';

  @override
  Iterable<Finding> run(RuleContext context) {
    final mismatches = <String, _ArgTypeMismatch>{};

    for (final edge in context.edges) {
      final targetId = asString(edge['b']);
      final passedExpr = asString(edge['arg'])?.trim();
      final file = asString(edge['f']);
      final line = asInt(edge['l']);
      if (targetId == null ||
          passedExpr == null ||
          passedExpr.isEmpty ||
          file == null ||
          line == null ||
          line < 1) {
        continue;
      }

      final screen = context.screenById[targetId];
      if (screen == null) continue;
      final expectedRaw = asString(screen['arg'])?.trim();
      if (expectedRaw == null || expectedRaw.isEmpty) continue;
      final expected = stripNullability(expectedRaw);
      if (expected == 'Object' || expected == 'dynamic') continue;

      final actualType = _inferExpressionType(context, file, line, passedExpr);
      if (actualType == null) continue;
      final actual = stripNullability(actualType);
      if (actual == 'Object' || actual == 'dynamic') continue;

      // Stay silent if actual is a subtype of expected OR expected is a subtype
      // of actual (valid downcast from a supertype/interface at runtime).
      if (context.isSubtypeOf(actual, expected) ||
          context.isSubtypeOf(expected, actual)) {
        continue;
      }

      final key = '$targetId|$actual|$expected';
      mismatches
          .putIfAbsent(key, () => _ArgTypeMismatch(targetId, actual, expected))
          .evidence
          .add(Evidence(file, line));
    }

    return [
      for (final item in mismatches.values)
        Finding(
          rule: id,
          severity: Severity.bug,
          title:
              '${item.screenId} expects ${item.expectedType}, but receives ${item.actualType}',
          detail:
              'The route for ${item.screenId} casts arguments as ${item.expectedType}, '
              'while this navigation passes ${item.actualType}, which fails the cast at runtime.',
          evidence: dedupeEvidence(item.evidence),
          fix:
              'Pass a ${item.expectedType} argument or update the route cast for ${item.screenId}.',
        ),
    ];
  }

  String? _inferExpressionType(
    RuleContext context,
    String file,
    int line,
    String expr,
  ) {
    final trimmed = expr.trim();
    if (trimmed.isEmpty) return null;

    // 1. Primitive literals.
    if ((trimmed.startsWith("'") && trimmed.endsWith("'")) ||
        (trimmed.startsWith('"') && trimmed.endsWith('"'))) {
      return 'String';
    }
    if (trimmed == 'true' || trimmed == 'false') return 'bool';
    if (RegExp(r'^-?\d+$').hasMatch(trimmed)) return 'int';
    if (RegExp(r'^-?\d+\.\d+$').hasMatch(trimmed)) return 'double';

    // 2. Typed list or map literal.
    final typedList = RegExp(
      r'^(?:const\s+)?<([^>]+)>\s*\[',
    ).firstMatch(trimmed);
    if (typedList != null) return 'List<${typedList.group(1)!.trim()}>';

    // Untyped list literal with unambiguous single constructor element(s).
    if (trimmed.startsWith('[') && trimmed.endsWith(']')) {
      final inner = trimmed.substring(1, trimmed.length - 1).trim();
      final ctorMatch = RegExp(
        r'^(?:const\s+)?([A-Z]\w*)(?:\.\w+)?\s*\(',
      ).firstMatch(inner);
      if (ctorMatch != null) {
        return 'List<${ctorMatch.group(1)!}>';
      }
      if ((inner.startsWith("'") && inner.endsWith("'")) ||
          (inner.startsWith('"') && inner.endsWith('"'))) {
        return 'List<String>';
      }
      return null;
    }

    // Map literal.
    if (trimmed.startsWith('{') && trimmed.endsWith('}')) {
      return 'Map';
    }

    // 3. Direct constructor invocation: `const Foo(...)` or `Foo.named(...)`.
    final ctor = RegExp(
      r'^(?:const\s+)?([A-Z]\w*(?:<[^()]+>)?)(?:\.[a-z]\w*)?\s*\(',
    ).firstMatch(trimmed);
    if (ctor != null) {
      final name = ctor.group(1)!;
      final base = baseTypeName(name);
      if (base != null &&
          (context.classesByName.containsKey(base) ||
              _knownDartTypes.contains(base))) {
        return name;
      }
    }

    // 4. Explicit `as Type` cast.
    final asCast = RegExp(
      r'\bas\s+([A-Z]\w*(?:<[^>]+>)?\??)$',
    ).firstMatch(trimmed);
    if (asCast != null) return asCast.group(1);

    // 5. Variable / field / property lookup using IR of the enclosing file.
    final irFile = context.irByFile[file];
    if (irFile != null) {
      final resolved = _resolveFromIr(context, irFile, line, trimmed);
      if (resolved != null) return resolved;
    }

    // 6. AST fallback when source file is on disk.
    final parsed = context.parseFile(file);
    if (parsed != null) {
      return _resolveFromAst(parsed.unit, parsed.lineInfo, line, trimmed);
    }

    return null;
  }

  String? _resolveFromIr(
    RuleContext context,
    Map<String, Object?> irFile,
    int line,
    String expr,
  ) {
    // Check top-level variables.
    final topVar = context.varsByName[expr];
    if (topVar != null) {
      final t = asString(topVar['t']);
      if (t != null && t.isNotEmpty) return t;
      if (asString(topVar['s']) != null) return 'String';
    }

    // Find enclosing class and method at `line`.
    Map<String, Object?>? enclosingClass;
    Map<String, Object?>? enclosingMethod;
    for (final cls in asMapList(irFile['classes'])) {
      for (final m in asMapList(cls['m'])) {
        final start = asInt(m['l']) ?? 0;
        final end = asInt(m['e']) ?? start;
        if (line >= start && line <= end) {
          enclosingClass = cls;
          enclosingMethod = m;
          break;
        }
      }
      if (enclosingMethod != null) break;
    }

    if (enclosingClass == null) return null;

    // Simple identifier: check local `#var`, method params, then class fields.
    if (RegExp(r'^[a-zA-Z_]\w*$').hasMatch(expr)) {
      if (enclosingMethod != null) {
        final paramType = _typeFromParams(asString(enclosingMethod['p']), expr);
        if (paramType != null) return paramType;
        for (final op in asMapList(enclosingMethod['ops'])) {
          if (asString(op['n']) == '#var' && asString(op['s']) == expr) {
            final src = asString(op['src']);
            if (src != null) {
              final inferred = _inferSimpleInit(context, src);
              if (inferred != null) return inferred;
            }
          }
        }
      }
      final fields = asMap(enclosingClass['fields']);
      final fieldType = asString(fields?[expr]);
      if (fieldType != null &&
          fieldType != 'dynamic' &&
          RegExp(
            r'^[A-Z]|^(int|double|bool|num|String)\b',
          ).hasMatch(fieldType)) {
        return fieldType;
      }
    }

    // `widget.foo` -> look up field `foo` on the widget class of `State<Widget>`.
    if (expr.startsWith('widget.')) {
      final fieldName = expr.substring('widget.'.length);
      final ext = asString(enclosingClass['x']) ?? '';
      final widgetMatch = RegExp(r'State<(\w+)>').firstMatch(ext);
      if (widgetMatch != null) {
        final widgetClasses = context.classesByName[widgetMatch.group(1)!];
        if (widgetClasses != null && widgetClasses.isNotEmpty) {
          final fields = asMap(widgetClasses.first['fields']);
          final fieldType = asString(fields?[fieldName]);
          if (fieldType != null && fieldType != 'dynamic') return fieldType;
        }
      }
    }

    // `state.foo` -> check enclosing `if: state is SomeState` from IR ops.
    if (expr.startsWith('state.') && enclosingMethod != null) {
      final fieldName = expr.substring('state.'.length);
      for (final op in asMapList(enclosingMethod['ops'])) {
        if (asInt(op['l']) == line) {
          final cond = asString(op['if']) ?? '';
          final isMatch = RegExp(r'state\s+is\s+(\w+)').firstMatch(cond);
          if (isMatch != null) {
            final stateClasses = context.classesByName[isMatch.group(1)!];
            if (stateClasses != null && stateClasses.isNotEmpty) {
              final fields = asMap(stateClasses.first['fields']);
              final fieldType = asString(fields?[fieldName]);
              if (fieldType != null && fieldType != 'dynamic') return fieldType;
            }
          }
        }
      }
    }

    return null;
  }

  String? _inferSimpleInit(RuleContext context, String src) {
    final trimmed = src.trim();
    if ((trimmed.startsWith("'") && trimmed.endsWith("'")) ||
        (trimmed.startsWith('"') && trimmed.endsWith('"'))) {
      return 'String';
    }
    if (trimmed == 'true' || trimmed == 'false') return 'bool';
    if (RegExp(r'^-?\d+$').hasMatch(trimmed)) return 'int';
    if (RegExp(r'^-?\d+\.\d+$').hasMatch(trimmed)) return 'double';
    final ctor = RegExp(
      r'^(?:const\s+)?([A-Z]\w*(?:<[^()]+>)?)(?:\.[a-z]\w*)?\s*\(',
    ).firstMatch(trimmed);
    if (ctor != null) {
      final name = ctor.group(1)!;
      final base = baseTypeName(name);
      if (base != null &&
          (context.classesByName.containsKey(base) ||
              _knownDartTypes.contains(base))) {
        return name;
      }
    }
    return null;
  }

  String? _typeFromParams(String? params, String name) {
    if (params == null || params.isEmpty) return null;
    final match = RegExp(
      r'([A-Z]\w*(?:<[^>]+>)?\??|(?:int|double|bool|num|String)\??)\s+' +
          RegExp.escape(name) +
          r'\b',
    ).firstMatch(params);
    return match?.group(1);
  }

  String? _resolveFromAst(
    CompilationUnit unit,
    dynamic lineInfo,
    int targetLine,
    String ident,
  ) {
    if (!RegExp(r'^[a-zA-Z_]\w*$').hasMatch(ident)) return null;
    final finder = _LocalVarTypeFinder(ident, targetLine, unit);
    unit.accept(finder);
    return finder.resolvedType;
  }

  static const Set<String> _knownDartTypes = {
    'String',
    'int',
    'double',
    'num',
    'bool',
    'List',
    'Map',
    'Set',
    'DateTime',
    'Duration',
    'Uri',
  };
}

class _ArgTypeMismatch {
  _ArgTypeMismatch(this.screenId, this.actualType, this.expectedType);

  final String screenId;
  final String actualType;
  final String expectedType;
  final List<Evidence> evidence = [];
}

class _LocalVarTypeFinder extends RecursiveAstVisitor<void> {
  _LocalVarTypeFinder(this.name, this.targetLine, this.unit);

  final String name;
  final int targetLine;
  final CompilationUnit unit;
  String? resolvedType;

  @override
  void visitVariableDeclarationList(VariableDeclarationList node) {
    final typeName = node.type?.toSource();
    if (typeName != null) {
      for (final v in node.variables) {
        if (v.name.lexeme == name) {
          final line = unit.lineInfo.getLocation(v.offset).lineNumber;
          if (line <= targetLine) {
            resolvedType = typeName;
          }
        }
      }
    }
    super.visitVariableDeclarationList(node);
  }

  @override
  void visitRegularFormalParameter(RegularFormalParameter node) {
    if (node.name?.lexeme == name && node.type != null) {
      final line = unit.lineInfo.getLocation(node.offset).lineNumber;
      if (line <= targetLine) {
        resolvedType ??= node.type!.toSource();
      }
    }
    super.visitRegularFormalParameter(node);
  }
}

/// Reports named-route navigation calls whose resolved literal route is not
/// registered in the app's route table.
class RouteNotRegisteredRule extends Rule {
  const RouteNotRegisteredRule();

  @override
  String get id => 'route-not-registered';

  @override
  String get summary =>
      'A navigation call references a literal named route that is not registered anywhere in the app.';

  static const Set<String> _namedNavMethods = {
    'pushNamed',
    'pushReplacementNamed',
    'popAndPushNamed',
    'pushNamedAndRemoveUntil',
    'restorablePushNamed',
    'restorablePushReplacementNamed',
    'restorablePopAndPushNamed',
    'restorablePushNamedAndRemoveUntil',
  };

  @override
  Iterable<Finding> run(RuleContext context) {
    final registered = _collectRegisteredRoutes(context);
    if (registered.isEmpty || _hasDynamicRouteResolver(context)) {
      return const [];
    }

    final missingByRoute = <String, List<Evidence>>{};
    for (final file in context.ir) {
      final filePath = asString(file['f']) ?? '';
      for (final cls in asMapList(file['classes'])) {
        final clsName = asString(cls['n']);
        for (final method in asMapList(cls['m'])) {
          _scanOps(
            context,
            filePath,
            clsName,
            asMapList(method['ops']),
            registered,
            missingByRoute,
          );
        }
      }
      for (final fn in asMapList(file['funcs'])) {
        _scanOps(
          context,
          filePath,
          null,
          asMapList(fn['ops']),
          registered,
          missingByRoute,
        );
      }
    }

    return [
      for (final entry in missingByRoute.entries)
        Finding(
          rule: id,
          severity: Severity.risk,
          title: 'Route "${entry.key}" is navigated to but not registered',
          detail:
              'Navigation calls open "${entry.key}", which does not match any '
              'registered route in the app, so navigation will fail at runtime.',
          evidence: dedupeEvidence(entry.value),
          fix:
              'Register "${entry.key}" in the route table or fix the route name.',
        ),
    ];
  }

  Set<String> _collectRegisteredRoutes(RuleContext context) {
    final routes = <String>{};

    // 1. Routes from map screens.
    for (final screen in context.screens) {
      final route = asString(screen['route']);
      if (route != null && route.startsWith('/')) {
        routes.add(route);
      }
    }

    // 2. Routes from `onGenerateRoute` switch cases, `routes:` maps, and GoRoute/AppRoute.
    for (final file in context.ir) {
      for (final cls in asMapList(file['classes'])) {
        final clsName = asString(cls['n']);
        for (final method in asMapList(cls['m'])) {
          for (final op in asMapList(method['ops'])) {
            final switchCase = asString(op['case']);
            if (switchCase != null) {
              final resolved = context.resolveConstString(
                switchCase,
                inClass: clsName,
              );
              if (resolved != null && resolved.startsWith('/')) {
                routes.add(resolved);
              }
            }
            final opName = asString(op['n']) ?? '';
            if (opName == 'GoRoute' || opName == 'AppRoute') {
              final ns = asMap(op['ns']);
              final pathStr = asString(ns?['path']) ?? asString(op['s']);
              if (pathStr != null && pathStr.startsWith('/')) {
                routes.add(pathStr);
              }
            }
          }
        }
      }

      // Check AST for `routes: { '/foo': ... }` map literals on MaterialApp/CupertinoApp.
      final filePath = asString(file['f']);
      if (filePath != null) {
        final parsed = context.parseFile(filePath);
        if (parsed != null) {
          final collector = _RouteTableCollector(context);
          parsed.unit.accept(collector);
          routes.addAll(collector.routes);
        }
      }
    }

    return routes;
  }

  /// Stay silent if the app handles routes dynamically (e.g. URI prefix parsing
  /// inside `onGenerateRoute`) where static route-table checks cannot be complete.
  bool _hasDynamicRouteResolver(RuleContext context) {
    for (final file in context.ir) {
      for (final cls in asMapList(file['classes'])) {
        for (final method in asMapList(cls['m'])) {
          final name = asString(method['n']) ?? '';
          if (!name.toLowerCase().contains('generateroute')) continue;
          for (final op in asMapList(method['ops'])) {
            final opName = asString(op['n']) ?? '';
            if (opName == 'startsWith' ||
                opName == 'RegExp' ||
                opName == 'parse') {
              return true;
            }
          }
        }
      }
    }
    return false;
  }

  void _scanOps(
    RuleContext context,
    String filePath,
    String? clsName,
    List<Map<String, Object?>> ops,
    Set<String> registered,
    Map<String, List<Evidence>> missingByRoute,
  ) {
    for (final op in ops) {
      final name = asString(op['n']);
      if (name == null || !_namedNavMethods.contains(name)) continue;

      final line = asInt(op['l']);
      if (line == null || line < 1) continue;

      final posArgs = asStringList(op['pa']);
      // Navigator.pushNamed(context, '/route') -> index 1;
      // Navigator.of(context).pushNamed('/route') -> index 0.
      final target = asString(op['t']) ?? '';
      final argIndex = (target == 'Navigator' && posArgs.length >= 2) ? 1 : 0;
      if (argIndex >= posArgs.length) continue;

      final routeExpr = posArgs[argIndex];
      String? resolved;
      if (argIndex == 0 && asString(op['s']) != null) {
        final s = asString(op['s'])!;
        if (!s.contains('{') && !s.contains(r'$')) resolved = s;
      }
      resolved ??= context.resolveConstString(routeExpr, inClass: clsName);
      if (resolved == null || resolved.isEmpty || resolved == '/') continue;

      if (!registered.contains(resolved)) {
        (missingByRoute[resolved] ??= []).add(Evidence(filePath, line));
      }
    }
  }
}

class _RouteTableCollector extends RecursiveAstVisitor<void> {
  _RouteTableCollector(this.context);

  final RuleContext context;
  final Set<String> routes = {};

  @override
  void visitNamedArgument(NamedArgument node) {
    if (node.name.lexeme == 'routes' &&
        node.argumentExpression is SetOrMapLiteral) {
      final mapLit = node.argumentExpression as SetOrMapLiteral;
      for (final element in mapLit.elements) {
        if (element is MapLiteralEntry) {
          final key = context.resolveConstString(element.key.toSource());
          if (key != null && key.isNotEmpty) {
            routes.add(key);
          }
        }
      }
    }
    super.visitNamedArgument(node);
  }
}

/// Reports screens with no known incoming navigation path.
/// Skips reporting whenever unresolved navigation exists that could reach them.
class ScreenWithoutEntryRule extends Rule {
  const ScreenWithoutEntryRule();

  @override
  String get id => 'screen-without-entry';

  @override
  String get summary => 'A screen has no known navigation path leading to it.';

  static const Set<String> _entryRoutes = {'/', '/home', '/splash', '/intro'};

  @override
  Iterable<Finding> run(RuleContext context) {
    // Precision rule: if any unresolved navigation exists, it could reach any
    // screen dynamically, so stay silent.
    if (context.unresolvedNav.isNotEmpty) return const [];

    final incoming = <String>{
      for (final e in context.edges) ?asString(e['b']),
      for (final e in context.externalEntries) ?asString(e['b']),
    };

    // Also treat any screen referenced as `home:` of MaterialApp/CupertinoApp
    // or embedded inside another widget (e.g. tab bar / IndexedStack) as entered.
    final embeddedOrHome = _findEmbeddedScreens(context);
    incoming.addAll(embeddedOrHome);

    final unreached = <Map<String, Object?>>[];
    for (final screen in context.screens) {
      final kind = asString(screen['kind']);
      if (kind != 'screen') continue;
      final screenId = asString(screen['id']);
      if (screenId == null || incoming.contains(screenId)) continue;
      final route = asString(screen['route']) ?? '';
      if (_entryRoutes.contains(route)) continue;
      unreached.add(screen);
    }

    if (unreached.isEmpty) return const [];

    final evidence = dedupeEvidence([
      for (final s in unreached)
        if (asString(s['f']) case final f?) Evidence(f, asInt(s['l']) ?? 1),
    ]);
    if (evidence.isEmpty) return const [];

    final names = [for (final s in unreached) ?asString(s['id'])];
    final count = names.length;
    return [
      Finding(
        rule: id,
        severity: Severity.note,
        title:
            'No way in was found for $count ${count == 1 ? 'screen' : 'screens'}',
        detail:
            'No navigation path reaches ${names.join(', ')}. '
            'They may be unused or opened in a way static analysis does not follow.',
        evidence: evidence,
        fix:
            'Remove unused screens or link them from an active navigation flow.',
      ),
    ];
  }

  Set<String> _findEmbeddedScreens(RuleContext context) {
    final screenIds = context.screenById.keys.toSet();
    final found = <String>{};
    for (final file in context.ir) {
      for (final cls in asMapList(file['classes'])) {
        final clsName = asString(cls['n']) ?? '';
        for (final method in asMapList(cls['m'])) {
          final methodName = asString(method['n']) ?? '';
          // Skip router generator methods themselves so registering a route
          // does not count as an incoming navigation.
          if (methodName.toLowerCase().contains('route')) continue;
          for (final op in asMapList(method['ops'])) {
            final opName = asString(op['n']) ?? '';
            if (!screenIds.contains(opName) || opName == clsName) continue;
            final owners = asStringList(op['in']);
            if (owners.any(
              (o) =>
                  o.contains('MaterialApp') ||
                  o.contains('CupertinoApp') ||
                  o.contains('PageView') ||
                  o.contains('IndexedStack') ||
                  o.contains('TabBarView'),
            )) {
              found.add(opName);
            }
          }
        }
      }
    }
    return found;
  }
}
