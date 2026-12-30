import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

import '../atlas.dart';
import 'context.dart';
import 'health.dart';

/// Reports controller fields created inside a `State` subclass that are never
/// disposed in `dispose()`.
class ControllerNotDisposedRule extends Rule {
  const ControllerNotDisposedRule();

  @override
  String get id => 'controller-not-disposed';

  @override
  String get summary =>
      'A controller created by a State class is never disposed when the State is removed.';

  static const Set<String> _disposableTypes = {
    'TextEditingController',
    'ScrollController',
    'AnimationController',
    'TabController',
    'PageController',
    'FocusNode',
    'FocusScopeNode',
    'StreamController',
    'ValueNotifier',
    'TransformationController',
    'SearchController',
    'UndoHistoryController',
    'DraggableScrollableController',
    'CarouselController',
  };

  @override
  Iterable<Finding> run(RuleContext context) sync* {
    for (final file in context.ir) {
      final filePath = asString(file['f']) ?? '';
      // Without the source nothing about ownership can be verified.
      final parsed = context.parseFile(filePath);
      if (parsed == null) continue;
      final visitor = _StateClassVisitor(context, filePath, parsed.lineInfo);
      parsed.unit.accept(visitor);
      for (final state in visitor.states) {
        if (state.controllers.isNotEmpty) yield _controllerFinding(state);
        if (state.notifiers.isNotEmpty) yield _notifierFinding(state);
      }
    }
  }

  Finding _controllerFinding(_StateLeaks state) {
    final names = state.controllers.map((f) => f.name).join(', ');
    final single = state.controllers.length == 1;
    final fallback = state.controllers.any((f) => f.isFallback)
        ? ' Where a fallback is used (`??`), this applies only when the '
              'State creates the object itself.'
        : '';
    return Finding(
      rule: id,
      severity: Severity.risk,
      title: single
          ? '${state.name} creates $names without disposing it'
          : '${state.name} creates ${state.controllers.length} controllers without disposing them',
      detail:
          '${state.name} creates $names and never calls dispose() or close() '
          'on ${single ? 'it' : 'them'}, so what ${single ? 'it holds' : 'they hold'} '
          'is not released with the State.$fallback',
      evidence: state.evidence(state.controllers),
      fix:
          'Call dispose() (or close() for StreamController) on $names inside ${state.name}.dispose().',
    );
  }

  Finding _notifierFinding(_StateLeaks state) {
    final names = state.notifiers.map((f) => f.name).join(', ');
    return Finding(
      rule: id,
      severity: Severity.note,
      title: '${state.name} listens to $names and never disposes it',
      detail:
          '${state.name} adds a listener to $names without disposing it. A '
          'notifier owned by the State is normally freed with it, so this is '
          'not necessarily a leak.',
      evidence: state.evidence(state.notifiers),
      fix: 'Call dispose() on $names inside ${state.name}.dispose().',
    );
  }
}

/// A field holding a disposable object that its State constructs.
class _OwnedField {
  _OwnedField(this.name, this.line, this.type);

  final String name;
  final int line;
  String? type;
  bool isFallback = false;
}

/// The undisposed fields of one State class.
class _StateLeaks {
  _StateLeaks(this.name, this.filePath, List<_OwnedField> fields, this.listened)
    : controllers = [
        for (final f in fields)
          if (f.type != 'ValueNotifier') f,
      ],
      notifiers = [
        for (final f in fields)
          if (f.type == 'ValueNotifier' && listened.contains(f.name)) f,
      ];

  final String name;
  final String filePath;
  final Set<String> listened;
  final List<_OwnedField> controllers;

  /// Notifiers are only worth mentioning when the State listens to them.
  final List<_OwnedField> notifiers;

  List<Evidence> evidence(List<_OwnedField> fields) =>
      dedupeEvidence([for (final f in fields) Evidence(filePath, f.line)]);
}

/// Returns the disposable type constructed by [expr], if any.
String? _constructedType(Expression? expr) {
  String? name;
  if (expr is CascadeExpression) return _constructedType(expr.target);
  if (expr is InstanceCreationExpression) {
    name = baseTypeName(expr.constructorName.type.toSource());
  } else if (expr is MethodInvocation) {
    final target = expr.target;
    if (target == null) name = expr.methodName.name;
    if (target is SimpleIdentifier) name = target.name;
  }
  return ControllerNotDisposedRule._disposableTypes.contains(name)
      ? name
      : null;
}

class _StateClassVisitor extends RecursiveAstVisitor<void> {
  _StateClassVisitor(this.context, this.filePath, this.lineInfo);

  final RuleContext context;
  final String filePath;
  final LineInfo lineInfo;
  final List<_StateLeaks> states = [];

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    super.visitClassDeclaration(node);
    final ext = node.extendsClause?.superclass.toSource() ?? '';
    if (!RegExp(r'^(?:Consumer)?State<').hasMatch(ext)) return;
    final body = node.body;
    if (body is! BlockClassBody) return;

    final fields = _declaredFields(body);
    if (fields.isEmpty) return;
    final usage = _FieldUsage(fields.keys.toSet());
    node.accept(usage);

    for (final entry in usage.constructed.entries) {
      final field = fields[entry.key]!;
      field.type ??= entry.value;
      field.isFallback |= usage.fallbacks.contains(entry.key);
    }

    final disposed = {
      ...usage.disposed,
      ..._handledByDispose(body, fields.keys.toSet()),
    };
    final leaked = [
      for (final f in fields.values)
        if (f.type != null &&
            !disposed.contains(f.name) &&
            !namedByProjectMixin(context, filePath, node, f.name))
          f,
    ]..sort((a, b) => a.line.compareTo(b.line));
    final state = _StateLeaks(
      node.namePart.typeName.lexeme,
      filePath,
      leaked,
      usage.listened,
    );
    if (state.controllers.isNotEmpty || state.notifiers.isNotEmpty) {
      states.add(state);
    }
  }

  /// Instance fields by name. [_OwnedField.type] stays null until a
  /// construction inside the State is seen.
  Map<String, _OwnedField> _declaredFields(BlockClassBody body) {
    final fields = <String, _OwnedField>{};
    for (final member in body.members) {
      if (member is! FieldDeclaration || member.isStatic) continue;
      for (final v in member.fields.variables) {
        var initializer = v.initializer;
        var isFallback = false;
        if (initializer is BinaryExpression &&
            initializer.operator.lexeme == '??') {
          initializer = initializer.rightOperand;
          isFallback = true;
        }
        final line = lineInfo.getLocation(v.offset).lineNumber;
        fields[v.name.lexeme] = _OwnedField(
          v.name.lexeme,
          line,
          _constructedType(initializer),
        )..isFallback = isFallback;
      }
    }
    return fields;
  }

  /// Fields that `dispose()`, or a method it calls, disposes or hands on.
  Set<String> _handledByDispose(BlockClassBody body, Set<String> names) {
    final methods = {
      for (final m in body.members)
        if (m is MethodDeclaration) m.name.lexeme: m,
    };
    final handled = <String>{};
    final queue = ['dispose'];
    final seen = <String>{};
    while (queue.isNotEmpty) {
      final method = methods[queue.removeLast()];
      if (method == null || !seen.add(method.name.lexeme)) continue;
      final finder = _DisposeRefFinder(names, methods.keys.toSet());
      method.body.accept(finder);
      handled.addAll(finder.handled);
      queue.addAll(finder.calledHelpers);
    }
    return handled;
  }
}

/// A project mixin of [node] that names [field] may be the one releasing it.
bool namedByProjectMixin(
  RuleContext context,
  String filePath,
  ClassDeclaration node,
  String field,
) {
  for (final type in node.withClause?.mixinTypes ?? const <NamedType>[]) {
    for (final declared
        in context.classesByName[type.name.lexeme] ??
            const <Map<String, Object?>>[]) {
      final source = context.readFile(asString(declared['f']) ?? '');
      if (source == null) continue;
      if (asString(declared['f']) == filePath) continue;
      if (RegExp('\\b${RegExp.escape(field)}\\b').hasMatch(source)) {
        return true;
      }
    }
  }
  return false;
}

/// The name of the field [expr] refers to (`_c` or `this._c`).
String? fieldNameOf(Expression? expr) {
  if (expr is SimpleIdentifier) return expr.name;
  if (expr is PropertyAccess && expr.target is ThisExpression) {
    return expr.propertyName.name;
  }
  return null;
}

/// How the whole State class uses its fields.
class _FieldUsage extends RecursiveAstVisitor<void> {
  _FieldUsage(this.names);

  final Set<String> names;
  final Map<String, String> constructed = {};
  final Set<String> fallbacks = {};
  final Set<String> disposed = {};
  final Set<String> listened = {};

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final name = fieldNameOf(node.leftHandSide);
    if (name != null && names.contains(name)) {
      var value = node.rightHandSide;
      var isFallback = node.operator.lexeme == '??=';
      if (value is BinaryExpression && value.operator.lexeme == '??') {
        value = value.rightOperand;
        isFallback = true;
      }
      final type = _constructedType(value);
      if (type != null) {
        constructed[name] = type;
        if (isFallback) fallbacks.add(name);
      }
    }
    super.visitAssignmentExpression(node);
  }

  @override
  void visitCascadeExpression(CascadeExpression node) {
    var target = node.target;
    if (target is AssignmentExpression) target = target.leftHandSide;
    final parent = node.parent;
    final name = parent is VariableDeclaration
        ? parent.name.lexeme
        : parent is AssignmentExpression
        ? fieldNameOf(parent.leftHandSide)
        : fieldNameOf(target);
    for (final section in node.cascadeSections) {
      if (section is! MethodInvocation) continue;
      _record(name, section.methodName.name);
    }
    super.visitCascadeExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final method = node.methodName.name;
    _record(fieldNameOf(node.target), method);
    // Handed to a registration or auto-dispose helper, or a collection.
    final lower = method.toLowerCase();
    if (method == 'add' ||
        method == 'addAll' ||
        lower.contains('dispose') ||
        lower.contains('register')) {
      for (final arg in node.argumentList.arguments) {
        final name = fieldNameOf(arg.argumentExpression);
        if (name != null) disposed.add(name);
      }
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    // A `_c.dispose` tear-off handed to someone else.
    final member = node.identifier.name;
    if (member == 'dispose' || member == 'close') {
      disposed.add(node.prefix.name);
    }
    super.visitPrefixedIdentifier(node);
  }

  void _record(String? name, String method) {
    if (name == null || !names.contains(name)) return;
    if (method == 'dispose' || method == 'close') disposed.add(name);
    if (method == 'addListener') listened.add(name);
    if (method == 'removeListener') listened.remove(name);
  }
}

/// Finds fields that are disposed, or passed somewhere that may dispose them,
/// inside `dispose()` or one of its helpers.
class _DisposeRefFinder extends RecursiveAstVisitor<void> {
  _DisposeRefFinder(this.names, this.methodNames);

  final Set<String> names;
  final Set<String> methodNames;
  final Set<String> handled = {};
  final Set<String> calledHelpers = {};

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.target;
    if ((target == null || target is ThisExpression) &&
        methodNames.contains(node.methodName.name)) {
      calledHelpers.add(node.methodName.name);
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (!names.contains(node.name)) return;
    Expression use = node;
    final direct = node.parent;
    if (direct is PropertyAccess && direct.target is ThisExpression) {
      use = direct;
    }
    if (_isHandedOn(use)) handled.add(node.name);
  }

  /// False when [use] only reads a member of the field or assigns to it.
  bool _isHandedOn(Expression use) {
    final parent = use.parent;
    if (parent is MethodInvocation && parent.target == use) {
      return const {'dispose', 'close'}.contains(parent.methodName.name);
    }
    if (parent is PrefixedIdentifier && parent.prefix == use) return false;
    if (parent is PropertyAccess && parent.target == use) return false;
    if (parent is AssignmentExpression && parent.leftHandSide == use) {
      return false;
    }
    if (parent is CascadeExpression) {
      return parent.cascadeSections.any(
        (s) => s is MethodInvocation && s.methodName.name == 'dispose',
      );
    }
    return true;
  }
}
