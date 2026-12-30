/// Device storage: shared preferences, secure storage, Hive, get_storage,
/// sqflite, sembast, drift, Isar, ObjectBox, HydratedBloc, files and a few packages that persist state.
///
/// The receiver's type decides. Where the key is a parameter of a project
/// wrapper, the operation is reported at the callers that give it.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../types/analysis.dart';
import 'adapter_match.dart';
import 'backend_calls.dart';
import 'database_access.dart';
import 'hydrated_state.dart';
import 'lifting.dart';
import 'sinks.dart';
import 'symbol_index.dart';

/// A detected local storage read/write/delete operation.
class StorageOp {
  const StorageOp({
    required this.operation,
    required this.target,
    required this.key,
    required this.className,
    required this.methodName,
    required this.file,
    required this.line,
    this.by = const [],
  });

  /// Callers of the accessor that wraps this one access of a fixed key.
  final List<StorageUse> by;

  final String operation;
  final String? target;
  final String key;
  final String className;
  final String methodName;
  final String file;
  final int line;
}

/// A place that reaches storage through an accessor.
typedef StorageUse = ({String file, int line, String cls, String method});

/// The most callers listed for one accessor.
const int _maxAccessorCallers = 100;

/// One storage access found in the source.
class _Access {
  _Access({this.key, this.container, this.fixedKey, this.liftable = true});

  /// The entry key.
  final Expression? key;

  /// The box, table, store or file that holds it.
  final Expression? container;

  /// A key known from the call itself.
  final String? fixedKey;
  final bool liftable;
}

const Set<String> _preferenceTypes = {
  'SharedPreferences',
  'SyncedSharedPreferences',
  'SharedPreferencesAsync',
  'SharedPreferencesWithCache',
};
const Set<String> _boxTypes = {'Box', 'LazyBox', 'BoxBase', 'CollectionBox'};
const Set<String> _boxMethods = {
  'get', 'getAt', 'put', 'putAt', 'putAll', 'add', 'addAll', 'delete', //
  'deleteAt', 'deleteAll', 'clear', 'containsKey', 'toMap', 'valuesBetween',
  'deleteFromDisk',
};
const Set<String> _boxProperties = {
  'values', 'keys', 'isEmpty', 'isNotEmpty', //
};
const Set<String> _secureMethods = {
  'read', 'write', 'delete', 'containsKey', 'readAll', 'deleteAll', //
};
const Set<String> _getStorageMethods = {
  'read', 'write', 'remove', 'erase', 'writeIfNull', 'hasData', //
};
const Set<String> _sqlTypes = {
  'Database', 'DatabaseExecutor', 'Transaction', 'Batch', //
};
const Set<String> _sqlMethods = {
  'insert', 'query', 'update', 'delete', 'rawQuery', 'rawInsert', //
  'rawUpdate', 'rawDelete',
};
const Set<String> _sembastMethods = {
  'put', 'get', 'delete', 'update', 'add', 'find', 'findFirst', 'count', //
  'getSnapshot', 'getSnapshots', 'onSnapshot', 'onSnapshots', 'drop',
};
const Set<String> _fileMethods = {
  'writeAsString', 'writeAsStringSync', 'writeAsBytes', 'writeAsBytesSync', //
  'openWrite', 'readAsString', 'readAsStringSync', 'readAsBytes',
  'readAsBytesSync', 'readAsLines', 'readAsLinesSync', 'openRead', 'delete',
  'deleteSync', 'create', 'createSync', 'rename', 'renameSync', 'copy',
  'copySync', 'exists', 'existsSync',
};

typedef _Value = ({Text key, Set<AstNode> needs, bool contained});

/// Scans the project for storage operations.
///
/// [claimed] collects the nodes the operations are reported at.
List<StorageOp> extractStorageOps(
  SymbolIndex index,
  Analysis analysis, {
  AdapterMatcher? adapters,
  Set<AstNode>? claimed,
}) {
  final matcher = adapters ?? AdapterMatcher(analysis);
  final results = <(String, int, String, String), StorageOp>{};
  // Accesses reported where they are written.
  final sinks = <(String, int), AstNode>{};
  // The callers of a wrapper whose callers all agree on the key.
  final shared = <(String, int), List<AstNode>>{};

  void record(
    AstNode site,
    String operation,
    String? on,
    String key, {
    int? atLine,
  }) {
    claimed?.add(site);
    final owner = ownerOf(analysis, index, site);
    final file = analysis.project.unitOf(site).path;
    final line = atLine ?? analysis.project.lineOf(site);
    results[(file, line, operation, key)] = StorageOp(
      operation: operation,
      target: on,
      key: key,
      className: owner.cls,
      methodName: owner.method,
      file: file,
      line: line,
    );
  }

  void access(Expression sink, String operation, String? on, _Access access) {
    final uses = follow<_Value>(
      analysis,
      sink,
      evaluate: (env) => _evaluate(analysis, access, env),
      needs: (v) => v.needs,
      runtimeAtSink: true,
      concrete: (v) => !access.liftable || v.contained || v.key.significant,
      opaque: matcher.inStorageHelper,
    );
    // Callers that all give the same key make one access, written in the
    // wrapper; they are listed with it.
    final keys = {for (final use in uses) use.value.key.text};
    if (uses.length > 1 &&
        keys.length == 1 &&
        !keys.single.contains('{') &&
        uses.every((use) => !identical(use.site, sink))) {
      record(sink, operation, on, keys.single);
      final unit = analysis.project.unitOf(sink);
      shared[(unit.path, analysis.project.lineOf(sink))] = [
        for (final use in uses) use.site,
      ];
      return;
    }
    for (final use in uses) {
      // `read(key)` where `key` is a field: the objects declare the keys.
      final declared = use.value.key.text.startsWith('{')
          ? _declaredKeys(analysis, use.site)
          : const <(Expression, String)>[];
      if (declared.isNotEmpty) {
        for (final (at, key) in declared) {
          record(at, operation, on, key);
        }
        continue;
      }
      if (identical(use.site, sink)) {
        final unit = analysis.project.unitOf(sink);
        sinks[(unit.path, analysis.project.lineOf(sink))] = sink;
      }
      record(use.site, operation, on, use.value.key.text);
    }
  }

  final shipped = analysis.project.reachableFromMain();
  for (final call in analysis.calls.calls) {
    if (!shipped.contains(call.unit) ||
        analysis.project.isGenerated(call.unit)) {
      continue;
    }
    // An access inside an adapted helper is told by the helper's callers.
    if (matcher.inStorageHelper(call.node)) continue;
    final adapter = matcher.storage(call);
    final found = adapter == null
        ? _accessOf(analysis, call)
        : _Access(key: matcher.argument(call, adapter.key), fixedKey: '(all)');
    if (found != null) {
      final operation = adapter?.op ?? call.name;
      access(call.node, operation, receiverOf(call)?.toSource(), found);
    }
  }
  // `box.values`, `box.isNotEmpty`.
  for (final read in analysis.memberReads(_boxProperties)) {
    final type = analysis.resolver.typeOf(read.target)?.name;
    if (!_boxTypes.contains(type)) continue;
    if (matcher.inStorageHelper(read.node)) continue;
    access(
      read.node,
      read.name,
      read.target.toSource(),
      _Access(container: read.target),
    );
  }
  for (final access in hydratedAccesses(analysis)) {
    final method = access.method;
    final node = method.node;
    if (!shipped.contains(method.unit) || node is! MethodDeclaration) continue;
    record(
      node,
      access.operation,
      'HydratedStorage',
      access.token,
      // The line of the name, below `@override`.
      atLine: method.unit.lineInfo.getLocation(node.name.offset).lineNumber,
    );
  }
  return _withCallers(index, analysis, results.values.toList(), sinks, shared);
}

/// Adds, to each access of a fixed key that a small method wraps, the places
/// that call the method.
List<StorageOp> _withCallers(
  SymbolIndex index,
  Analysis analysis,
  List<StorageOp> ops,
  Map<(String, int), AstNode> sinks,
  Map<(String, int), List<AstNode>> shared,
) {
  final project = analysis.project;
  final wrapped = <AstNode, int>{};
  for (final op in ops) {
    final function = sinks[(op.file, op.line)] == null
        ? null
        : project.enclosingFunction(sinks[(op.file, op.line)]!);
    if (function != null) {
      wrapped[function.node] = (wrapped[function.node] ?? 0) + 1;
    }
  }
  StorageUse use(AstNode at) {
    final owner = ownerOf(analysis, index, at);
    return (
      file: project.unitOf(at).path,
      line: project.lineOf(at),
      cls: owner.cls,
      method: owner.method,
    );
  }

  List<StorageUse> callers(StorageOp op) {
    final agreeing = shared[(op.file, op.line)];
    if (agreeing != null) {
      return [for (final at in agreeing.take(_maxAccessorCallers)) use(at)];
    }
    final sink = sinks[(op.file, op.line)];
    final function = sink == null ? null : project.enclosingFunction(sink);
    if (function == null ||
        function.owner == null ||
        op.key.contains('{') ||
        wrapped[function.node] != 1 ||
        !_isAccessor(function)) {
      return const [];
    }
    return [
      for (final call in analysis.calls.callersOf(function.node))
        use(call.node),
      if (function.isGetter)
        for (final read in analysis.memberReads({function.name}))
          if (project.isA(
            analysis.resolver.typeOf(read.target)?.name,
            function.owner!.name,
          ))
            use(read.node),
    ].take(_maxAccessorCallers).toList();
  }

  return [
    for (final op in ops)
      StorageOp(
        operation: op.operation,
        target: op.target,
        key: op.key,
        className: op.className,
        methodName: op.methodName,
        file: op.file,
        line: op.line,
        by: callers(op),
      ),
  ];
}

/// A method that does nothing much besides the one access.
bool _isAccessor(FunctionInfo function) {
  final body = function.body;
  return body is ExpressionFunctionBody ||
      body is BlockFunctionBody && body.block.statements.length <= 2;
}

/// When the key passed at [site] is a field its class gets from the
/// constructor, the constructions of that class and its subclasses with the
/// key each one gives.
List<(Expression, String)> _declaredKeys(Analysis analysis, AstNode site) {
  final project = analysis.project;
  final call = site is Expression ? analysis.calls.callAt(site) : null;
  final passed = call?.named('key') ?? call?.at(0);
  if (passed is! SimpleIdentifier) return const [];
  final (holder, field) = _keyField(analysis, passed);
  if (holder == null) return const [];
  final keys = <(Expression, String)>[];
  for (final cls in [holder, ...project.subtypesOf(holder.name)]) {
    final parameters = cls.constructors['']?.parameters?.parameters;
    var position = 0;
    for (final parameter in parameters ?? <FormalParameter>[]) {
      final named = parameter.name?.lexeme == field;
      if (named) {
        for (final made in analysis.calls.constructionsOf(cls.name)) {
          final value = parameter.isNamed
              ? made.named(field)
              : made.at(position);
          if (value == null) continue;
          final text = analysis.evaluator.text(value);
          if (text.significant) keys.add((made.node, text.text));
        }
      }
      if (!parameter.isNamed) position++;
    }
  }
  return keys;
}

/// The field whose value [passed] is, and the class it is asked for on. The
/// key may arrive through an override: `T? read(String key)` implemented
/// below the class that calls `read(key)` with its own field.
(ClassInfo?, String) _keyField(Analysis analysis, SimpleIdentifier passed) {
  final declaration = analysis.resolver.lookup(passed.name, passed);
  if (declaration is FieldDeclarationRef) {
    return (declaration.variable.owner, passed.name);
  }
  final project = analysis.project;
  final method = project.enclosingFunction(passed);
  final cls = project.enclosingClass(passed);
  if (method == null || cls == null) return (null, '');
  final position =
      method.parameters?.parameters.indexWhere(
        (p) => p.name?.lexeme == passed.name,
      ) ??
      -1;
  if (position < 0) return (null, '');
  for (final call in analysis.calls.named(method.name)) {
    final caller = project.enclosingClass(call.node);
    if (caller == null || caller == cls) continue;
    if (!project.supertypes(cls.name).contains(caller.name)) continue;
    final argument = call.at(position);
    if (argument is SimpleIdentifier &&
        caller.fields.containsKey(argument.name)) {
      return (cls, argument.name);
    }
  }
  return (null, '');
}

_Value _evaluate(Analysis analysis, _Access access, Env env) {
  final evaluator = analysis.evaluator;
  final holder = access.container == null
      ? null
      : _containerName(analysis, access.container!, env, 0);
  final entry = access.key == null
      ? (access.fixedKey == null ? null : Text.fixed(access.fixedKey!))
      : evaluator.text(access.key!, env);
  if (holder != null && holder.significant) {
    final key = entry == null ? holder : holder + const Text.fixed('/') + entry;
    return (key: key, needs: const {}, contained: true);
  }
  final key = entry ?? holder ?? const Text.fixed('(all)');
  return (key: key, needs: key.needs, contained: false);
}

/// The name of the box or store [e] holds, followed to where it is opened.
Text? _containerName(Analysis analysis, Expression e, Env env, int depth) {
  if (depth > 8) return null;
  Text? next(Expression? x) =>
      x == null ? null : _containerName(analysis, x, env, depth + 1);

  switch (e) {
    case AwaitExpression():
      return next(e.expression);
    case ParenthesizedExpression():
      return next(e.expression);
    case PostfixExpression():
      return next(e.operand);
    case AssignmentExpression():
      return next(e.rightHandSide);
    case BinaryExpression():
      return next(e.leftOperand) ?? next(e.rightOperand);
    case ConditionalExpression():
      return next(e.thenExpression) ?? next(e.elseExpression);
    case SimpleIdentifier():
      final declaration = analysis.resolver.lookup(e.name, e);
      switch (declaration) {
        case LocalDeclaration():
          for (final value in declaration.values) {
            if (e.offset >= value.offset && e.end <= value.end) continue;
            final found = next(value);
            if (found != null) return found;
          }
        case FieldDeclarationRef():
          return _fieldContainer(analysis, declaration.variable, env, depth);
        case FunctionRef():
          for (final value in returnedExpressions(declaration.function.body)) {
            final found = next(value);
            if (found != null) return found;
          }
        case ParameterDeclaration():
          final argument = env
              .argument(declaration.parameter, declaration.function)
              .argument;
          return next(argument);
        case ClassRef() || null:
          break;
      }
      return null;
    case _:
      final call = analysis.calls.callAt(e);
      if (call == null) return null;
      // `StoreRef.main()` is sembast's unnamed store.
      if (call.constructed == 'StoreRef' && call.name == 'main') {
        return const Text.fixed('main');
      }
      if (const {
        'openBox', 'openLazyBox', 'box', 'lazyBox', 'store', 'StoreRef', //
        'getStoreRef',
      }.contains(call.name.isEmpty ? call.constructed : call.name)) {
        final name = call.at(0);
        return name == null ? null : analysis.evaluator.text(name, env);
      }
      for (final function in analysis.calls.targets(call)) {
        for (final value in returnedExpressions(function.body)) {
          final found = next(value);
          if (found != null) return found;
        }
      }
      // `box.then(...)`, `store.record(id)`.
      return next(call.target);
  }
}

Text? _fieldContainer(
  Analysis analysis,
  VariableInfo field,
  Env env,
  int depth,
) {
  Text? next(Expression? x) =>
      x == null ? null : _containerName(analysis, x, env, depth + 1);
  final direct = next(field.initializer);
  if (direct != null) return direct;
  for (final ctor in field.owner?.constructors.values ?? <FunctionInfo>[]) {
    final node = ctor.node;
    if (node is! ConstructorDeclaration) continue;
    for (final initializer in node.initializers) {
      if (initializer is ConstructorFieldInitializer &&
          initializer.fieldName.name == field.name) {
        return next(initializer.expression);
      }
    }
  }
  return null;
}

/// The storage access [call] makes, or `null`.
_Access? _accessOf(Analysis analysis, Call call) {
  final name = call.name;
  final project = analysis.project;
  final constructed = call.constructed;
  if (constructed != null) return null;

  final receiver = receiverOf(call);
  final receiverName = receiver?.toSource();
  _Access? packageAccess() {
    switch (receiverName) {
      case 'SpUtil'
          when project.classNamed('SpUtil') == null && name != 'getInstance':
        final write = RegExp(r'^(get|put|remove|clear|haveKey|reload)');
        if (!write.hasMatch(name) || name == 'reload') return null;
        return _Access(key: call.at(0), fixedKey: '(all)');
      case 'Hive':
        if (name == 'deleteBoxFromDisk') return _Access(key: call.at(0));
        if (name == 'deleteFromDisk') return _Access(fixedKey: '(all)');
      case 'AdaptiveTheme' when name == 'getThemeMode':
        return _Access(fixedKey: 'adaptive_theme');
      case 'FeatureDiscovery' when name == 'clearPreferences':
        return _Access(fixedKey: 'feature_discovery');
      case 'HomeWidget'
          when name == 'saveWidgetData' || name == 'getWidgetData':
        return _Access(key: call.at(0));
      case 'MultipartFile' when name == 'fromFile':
        return _Access(key: call.at(0), liftable: false);
    }
    if (receiverName != null &&
        receiverName.startsWith('AdaptiveTheme.of(') &&
        const {
          'setLight',
          'setDark',
          'setSystem',
          'setThemeMode',
          'reset',
        }.contains(name)) {
      return _Access(fixedKey: 'adaptive_theme');
    }
    if (name == 'deleteDatabase' && call.positional.length == 1) {
      return _Access(key: call.at(0), liftable: false);
    }
    return null;
  }

  final fromPackage = packageAccess();
  if (fromPackage != null) return fromPackage;

  final database = databaseKeyOf(analysis, call);
  if (database != null) return _Access(fixedKey: database, liftable: false);

  final type = receiverType(analysis, call);
  if (type == null) return null;
  final supers = project.supertypes(type);
  bool isAny(Set<String> types) => supers.any(types.contains);

  if (isAny(_preferenceTypes)) {
    if (name == 'clear' || name == 'getKeys') {
      return _Access(fixedKey: '(all)');
    }
    final keyed =
        name.startsWith('get') && name != 'getInstance' ||
        name.startsWith('set') && name != 'setPrefix' ||
        name == 'remove' ||
        name == 'containsKey';
    final key = call.named('key') ?? call.at(0);
    return keyed && key != null ? _Access(key: key) : null;
  }
  if (supers.contains('FlutterSecureStorage') &&
      _secureMethods.contains(name)) {
    return _Access(key: call.named('key'), fixedKey: '(all)');
  }
  if (supers.contains('GetStorage') && _getStorageMethods.contains(name)) {
    return _Access(key: call.at(0), fixedKey: '(all)');
  }
  if (isAny(_boxTypes) && _boxMethods.contains(name)) {
    const keyless = {'add', 'addAll', 'putAll', 'clear', 'toMap'};
    return _Access(
      container: receiver,
      key: keyless.contains(name) ? null : call.at(0),
    );
  }
  if (isAny(const {'StoreRef', 'RecordRef', 'QueryRef'}) &&
      _sembastMethods.contains(name)) {
    final record = receiver == null ? null : analysis.calls.callAt(receiver);
    return _Access(
      container: receiver,
      key: record?.name == 'record' ? record!.at(0) : null,
    );
  }
  if (isAny(_sqlTypes) &&
      _sqlMethods.contains(name) &&
      !call.unit.importsPackage('sembast') &&
      // Firestore has a `Transaction` too.
      backendRequestOf(analysis, call) == null) {
    return _Access(key: call.at(0), fixedKey: '(all)');
  }
  if (isAny(const {'File', 'Directory', 'FileSystemEntity'}) &&
      _fileMethods.contains(name) &&
      // Making a folder stores nothing.
      !(supers.contains('Directory') && name.startsWith('create'))) {
    final file = _filePath(analysis, receiver, 0);
    return _Access(key: file, fixedKey: receiverName, liftable: false);
  }
  if (isAny(const {
        'CacheManager',
        'DefaultCacheManager',
        'BaseCacheManager',
      }) &&
      const {'emptyCache', 'removeFile', 'putFile'}.contains(name)) {
    return _Access(fixedKey: type);
  }
  if (name == 'download' && supers.contains('Dio') && call.at(1) != null) {
    return _Access(key: call.at(1), liftable: false);
  }
  if (isAny(const {'GeneratedDatabase', 'DatabaseAccessor'}) ||
      (project.classNamed(type)?.superclass?.name.startsWith(r'_$') ?? false) &&
          call.unit.importsPackage('drift')) {
    if (const {'select', 'into', 'update', 'delete'}.contains(name) &&
        call.at(0) != null) {
      return _Access(fixedKey: call.at(0)!.toSource());
    }
  }
  return null;
}

/// The path given to the `File` or `Directory` that [e] holds.
Expression? _filePath(Analysis analysis, Expression? e, int depth) {
  if (e == null || depth > 5) return null;
  if (e is SimpleIdentifier) {
    final declaration = analysis.resolver.lookup(e.name, e);
    final values = switch (declaration) {
      LocalDeclaration() => declaration.values,
      FieldDeclarationRef(variable: final v) => [
        if (v.initializer != null) v.initializer!,
      ],
      _ => const <Expression>[],
    };
    for (final value in values) {
      final found = _filePath(analysis, value, depth + 1);
      if (found != null) return found;
    }
    return null;
  }
  final call = analysis.calls.callAt(e);
  return call != null && const {'File', 'Directory'}.contains(call.constructed)
      ? call.at(0)
      : null;
}
