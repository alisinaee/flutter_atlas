/// What the user can do on a screen: every callback written in a widget,
/// followed through local methods and helpers to the state holder it calls.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../types/analysis.dart';
import 'state_source.dart';

/// One call from a widget into a state holder.
class UserAction {
  const UserAction({
    required this.widget,
    required this.at,
    required this.holder,
    required this.method,
    required this.argument,
    this.callback,
    this.through,
  });

  /// The widget class the call is written in (a `State` counts as its own).
  final ClassInfo widget;

  /// The call or tear-off on the holder.
  final AstNode at;

  final ClassInfo holder;

  /// The holder method, or `add` for a Bloc event.
  final String method;

  /// The first argument, which names the event of `add`.
  final Expression? argument;

  /// The `onX:` argument this action runs from, when it is a user action.
  final NamedArgument? callback;

  /// The widget method the call was reached through, if any.
  final FunctionInfo? through;
}

/// One state write made by a widget.
class WriteAction {
  const WriteAction(this.widget, this.at, this.write, this.callback);

  final ClassInfo widget;
  final AstNode at;
  final StateWrite write;

  /// The `onX:` argument this write runs from, when it is a user action.
  final NamedArgument? callback;
}

/// Actions, the functions each one reaches and the holders each widget uses.
class UserActions {
  final List<UserAction> actions = [];
  final List<WriteAction> writes = [];

  /// Holder id to the widgets that build with it or look it up.
  final Map<String, Set<ClassInfo>> users = {};

  /// Function declaration to the actions that end up running it.
  final Map<AstNode, List<UserAction>> reaching = {};
}

const int _maxLocalDepth = 4;
const int _maxReachDepth = 6;

/// Finds the actions of every widget. [holders] is the ids of the state holder
/// classes; [sources] are asked for writes that are not method calls.
UserActions findActions(
  Analysis analysis,
  Set<String> holders, [
  List<StateSource> sources = const [],
]) {
  final finder = _Finder(analysis, holders, sources);
  for (final cls in analysis.project.allClasses) {
    if (finder.isView(cls)) finder.scan(cls);
  }
  for (final action in finder.result.actions) {
    if (action.callback != null) finder.reach(action);
  }
  return finder.result;
}

class _Finder {
  _Finder(this.analysis, this.holders, this.sources);

  final List<StateSource> sources;
  final Analysis analysis;
  final Set<String> holders;
  final UserActions result = UserActions();
  final Map<AstNode, List<AstNode>> _inside = {};
  final Set<(AstNode, AstNode?)> _seen = {};

  Project get project => analysis.project;

  bool isView(ClassInfo cls) =>
      cls.node is! ExtensionDeclaration &&
      !holders.contains(cls.id) &&
      (project.isWidget(cls) || project.isA(cls.name, 'State'));

  ClassInfo? holderOf(String? type, AstNode from) {
    if (type == null) return null;
    final cls = project.classNamed(type, project.unitOf(from));
    return cls != null && holders.contains(cls.id) ? cls : null;
  }

  /// Calls and property reads written under [node].
  List<AstNode> nodesIn(AstNode node) => _inside[node] ??= () {
    final collector = _Nodes();
    node.accept(collector);
    return collector.found;
  }();

  void scan(ClassInfo cls) {
    final collector = _Nodes();
    cls.node.accept(collector);
    for (final name in collector.types) {
      final holder = holderOf(name, cls.node);
      if (holder != null) (result.users[holder.id] ??= {}).add(cls);
    }
    for (final callback in collector.callbacks) {
      follow(cls, callback.argumentExpression, callback, null, 0);
    }
    // Calls made while building or starting, with no tap behind them.
    for (final node in collector.found) {
      _holderUse(cls, node, null, null);
    }
  }

  /// Walks what [node] runs when [callback] fires.
  void follow(
    ClassInfo cls,
    AstNode node,
    NamedArgument callback,
    FunctionInfo? through,
    int depth,
  ) {
    if (!_seen.add((node, callback))) return;
    // A tear-off: `onTap: _save` or `onTap: controller.save`.
    if (node is SimpleIdentifier) {
      final declaration = analysis.resolver.lookup(node.name, node);
      if (declaration is FunctionRef) {
        _local(cls, declaration.function, callback, depth);
      }
      return;
    }
    for (final inner in nodesIn(node)) {
      if (_holderUse(cls, inner, callback, through)) continue;
      final call = inner is Expression ? analysis.calls.callAt(inner) : null;
      if (call == null) continue;
      for (final target in analysis.calls.targets(call)) {
        _local(cls, target, callback, depth);
      }
      // A method passed on, as in `guard(_save)`.
      for (final argument in call.arguments.arguments) {
        final value = argument.argumentExpression;
        if (value is SimpleIdentifier) {
          follow(cls, value, callback, through, depth);
        }
      }
    }
  }

  void _local(
    ClassInfo cls,
    FunctionInfo function,
    NamedArgument callback,
    int depth,
  ) {
    final body = function.body;
    if (body == null || depth >= _maxLocalDepth) return;
    final owner = function.owner;
    if (owner != null && holders.contains(owner.id)) return;
    follow(cls, body, callback, function, depth + 1);
  }

  /// Records [node] when one of the sources says it writes state.
  bool _stateWrite(ClassInfo cls, AstNode node, NamedArgument? callback) {
    for (final source in sources) {
      final write = source.writeAt(node);
      if (write == null) continue;
      (result.users[write.holder] ??= {}).add(cls);
      final seen = callback == null && result.writes.any((w) => w.at == node);
      if (!seen) {
        result.writes.add(WriteAction(cls, node, write, callback));
      }
      return true;
    }
    return false;
  }

  /// Records [node] when it is a call or tear-off on a state holder.
  bool _holderUse(
    ClassInfo cls,
    AstNode node,
    NamedArgument? callback,
    FunctionInfo? through,
  ) {
    if (_stateWrite(cls, node, callback)) return true;
    Expression? target;
    String name;
    Expression? argument;
    if (node is MethodInvocation) {
      target = node.realTarget;
      name = node.methodName.name;
      argument = node.argumentList.arguments.firstOrNull?.argumentExpression;
    } else if (node is PrefixedIdentifier && node.parent is! NamedType) {
      target = node.prefix;
      name = node.identifier.name;
    } else if (node is PropertyAccess) {
      target = node.realTarget;
      name = node.propertyName.name;
    } else {
      return false;
    }
    if (target == null) return false;
    final holder = holderOf(analysis.resolver.typeOf(target)?.name, node);
    if (holder == null) return false;
    final isEvent = name == 'add' && project.isA(holder.name, 'Bloc');
    if (!isEvent) {
      final method = project.method(holder.name, name);
      if (method == null || method.isGetter) return false;
    }
    (result.users[holder.id] ??= {}).add(cls);
    // The same call seen again without a callback adds nothing.
    if (callback == null && result.actions.any((a) => a.at == node)) {
      return true;
    }
    result.actions.add(
      UserAction(
        widget: cls,
        at: node,
        holder: holder,
        method: name,
        argument: argument,
        callback: callback,
        through: through,
      ),
    );
    return true;
  }

  /// Plain names passed as arguments of the call at [node].
  Iterable<SimpleIdentifier> _passedOn(Expression node) sync* {
    final call = analysis.calls.callAt(node);
    for (final argument in call?.arguments.arguments ?? <Argument>[]) {
      final value = argument.argumentExpression;
      if (value is SimpleIdentifier) yield value;
    }
  }

  /// Marks every function [action] ends up running.
  void reach(UserAction action) {
    final start = project.method(action.holder.name, action.method);
    if (start == null) return;
    final queue = [(start, 0)];
    final seen = <AstNode>{};
    while (queue.isNotEmpty) {
      final (function, depth) = queue.removeLast();
      if (!seen.add(function.node)) continue;
      (result.reaching[function.node] ??= []).add(action);
      final body = function.body;
      if (body == null || depth >= _maxReachDepth) continue;
      for (final node in nodesIn(body)) {
        // A method of the same class handed on as `onDone: _next`.
        if (node is! Expression) continue;
        for (final value in _passedOn(node)) {
          final method = function.owner?.methods[value.name];
          if (method != null) queue.add((method, depth + 1));
        }
        final call = analysis.calls.callAt(node);
        if (call == null) continue;
        for (final next in analysis.calls.targets(call)) {
          queue.add((next, depth + 1));
        }
      }
    }
  }
}

class _Nodes extends RecursiveAstVisitor<void> {
  final List<AstNode> found = [];
  final List<NamedArgument> callbacks = [];
  final Set<String> types = {};

  // `onTap`, and the names custom widgets use for the same thing.
  static final RegExp _callbackName = RegExp(
    r'^on[A-Z]|^on$|[Cc]allback$|[a-z](Tap|Pressed|Function)$|^action$',
  );

  @override
  void visitNamedArgument(NamedArgument node) {
    if (_callbackName.hasMatch(node.name.lexeme)) callbacks.add(node);
    super.visitNamedArgument(node);
  }

  @override
  void visitNamedType(NamedType node) {
    types.add(node.name.lexeme);
    super.visitNamedType(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    found.add(node);
    // A construction without `new`: `Get.put(CartController())`.
    if (node.realTarget == null) types.add(node.methodName.name);
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    found.add(node);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    found.add(node);
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    found.add(node);
    super.visitPropertyAccess(node);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    found.add(node);
    super.visitAssignmentExpression(node);
  }

  @override
  void visitPostfixExpression(PostfixExpression node) {
    found.add(node);
    super.visitPostfixExpression(node);
  }

  @override
  void visitPrefixExpression(PrefixExpression node) {
    found.add(node);
    super.visitPrefixExpression(node);
  }
}

/// `Widget.onTap` for a callback argument.
String callbackLabel(NamedArgument callback) {
  final label = callback.name.lexeme;
  final invocation = callback.parent?.parent;
  if (invocation is InstanceCreationExpression) {
    return '${invocation.constructorName.toSource()}.$label';
  }
  if (invocation is MethodInvocation) {
    final target = invocation.target?.toSource();
    final name = invocation.methodName.name;
    if (target == null) return '$name.$label';
    final short = target.length > 30 ? target.substring(0, 30) : target;
    return '$short.$name.$label';
  }
  return label;
}

/// What the control carrying [callback] says: a literal, or the localisation
/// key, found among its other arguments and their children.
String? controlText(NamedArgument callback) {
  final list = callback.parent;
  if (list is! ArgumentList) return null;
  final finder = _TextFinder();
  for (final argument in list.arguments) {
    if (identical(argument, callback) || finder.text != null) continue;
    argument.accept(finder);
  }
  return finder.text;
}

class _TextFinder extends RecursiveAstVisitor<void> {
  String? text;

  static final RegExp _localised = RegExp(
    r'(^|\.)(l10n|locale|localizations?|strings|tr|S\.of\(\w+\)|'
    r'AppLocalizations\.of\(\w+\)!?|LocaleKeys)$',
    caseSensitive: false,
  );
  static final RegExp _letter = RegExp(r'\p{L}', unicode: true);

  // Another callback's text belongs to another control.
  @override
  void visitFunctionExpression(FunctionExpression node) {}

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    final value = node.value;
    final asset = value.contains('/') || value.endsWith('.json');
    if (!asset && _letter.hasMatch(value)) text ??= value;
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    if (_localised.hasMatch(node.prefix.name)) text ??= node.identifier.name;
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    if (_localised.hasMatch(node.realTarget.toSource())) {
      text ??= node.propertyName.name;
    }
  }
}
