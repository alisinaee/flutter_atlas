/// Steps inside one screen: the pages of a `PageView`, `IndexedStack`,
/// `Stepper` or `switch (currentStep)`, and what moves between them.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../ir/ast_helpers.dart';
import '../types/analysis.dart';
import 'actions.dart';
import 'routes/screen_finder.dart';
import 'symbol_index.dart';

/// One page of a screen.
class ScreenStep {
  const ScreenStep(this.widget, this.index, this.file, this.line);

  final String widget;
  final int index;
  final String file;
  final int line;
}

/// A move from one page to another.
class StepEdge {
  const StepEdge({
    required this.from,
    required this.to,
    required this.method,
    required this.file,
    required this.line,
    this.condition,
  });

  /// `null` when the page the action starts on is not known.
  final int? from;
  final int to;
  final String method;
  final String file;
  final int line;
  final String? condition;
}

/// The steps of one screen.
class ScreenSteps {
  final List<ScreenStep> steps = [];
  final List<StepEdge> edges = [];
}

/// A move whose destination page cannot be known.
typedef UnknownMove = ({String widget, String file, int line, String source});

/// What holds the current page: a field of a class.
typedef _Holder = (String, String);

class _Container {
  _Container(this.holder, this.pages);

  final _Holder? holder;
  final List<(ClassInfo, Expression, int)> pages;
}

class _Move {
  _Move(this.holder, this.at, {this.delta, this.to});

  final _Holder holder;
  final AstNode at;

  /// `+1` or `-1` for next and previous.
  final int? delta;

  /// The page index for a jump.
  final int? to;
}

const Set<String> _pageMoves = {
  'nextPage',
  'previousPage',
  'animateToPage',
  'jumpToPage',
};
const int _maxForwarding = 3;
final RegExp _stepName = RegExp('step|page|index|stage', caseSensitive: false);

/// Finds the steps of every screen. [screenWidgets] maps a screen to the
/// widget classes it is built from.
({Map<String, ScreenSteps> screens, List<UnknownMove> unknown}) analyzeSteps({
  required Analysis analysis,
  required SymbolIndex index,
  required ScreenFinder finder,
  required Map<String, Set<String>> screenWidgets,
  required UserActions actions,
}) {
  final steps = _Steps(analysis, index, finder, actions);
  final moves = steps.moves();
  final screens = <String, ScreenSteps>{};
  final unknown = <(String, int), UnknownMove>{};
  final used = <_Move>{};
  for (final entry in screenWidgets.entries) {
    final found = steps.containers(entry.value);
    if (found.isEmpty) continue;
    final result = screens[entry.key] = ScreenSteps();
    for (final container in found) {
      for (final (cls, at, i) in container.pages) {
        result.steps.add(
          ScreenStep(
            cls.id,
            i,
            analysis.project.unitOf(at).path,
            analysis.project.lineOf(at),
          ),
        );
      }
      for (final move in moves.where((m) => m.holder == container.holder)) {
        used.add(move);
        steps.addEdges(result, container, move, unknown);
      }
    }
  }
  return (screens: screens, unknown: unknown.values.toList());
}

class _Steps {
  _Steps(this.analysis, this.index, this.finder, this.actions);

  final Analysis analysis;
  final SymbolIndex index;
  final ScreenFinder finder;
  final UserActions actions;

  Project get project => analysis.project;

  /// The class and field [e] names, such as a controller's `pageController`.
  _Holder? holderOf(Expression? e) {
    if (e == null) return null;
    if (e is PropertyAccess && e.propertyName.name == 'value') {
      return holderOf(e.target);
    }
    if (e is PrefixedIdentifier && e.identifier.name == 'value') {
      return holderOf(e.prefix);
    }
    final (Expression?, String) parts = switch (e) {
      SimpleIdentifier() => (null, e.name),
      PrefixedIdentifier() => (e.prefix, e.identifier.name),
      PropertyAccess() => (e.realTarget, e.propertyName.name),
      _ => (null, ''),
    };
    final (target, name) = parts;
    if (name.isEmpty) return null;
    if (target == null || target is ThisExpression) {
      final cls = project.enclosingClass(e);
      return cls == null ? null : (cls.name, name);
    }
    if (target.toSource() == 'widget') {
      final state = project.enclosingClass(e);
      final widget = state?.superclass?.args.firstOrNull?.name;
      return widget == null ? null : (widget, name);
    }
    final type = analysis.resolver.typeOf(target)?.name;
    return type == null ? null : (type, name);
  }

  /// Every move in the project, with forwarding helpers followed to the
  /// callers that pass the controller.
  List<_Move> moves() {
    final found = <_Move>[];
    for (final call in analysis.calls.calls) {
      final target = call.target;
      if (!_pageMoves.contains(call.name) || target == null) continue;
      final type = analysis.resolver.typeOf(target)?.name;
      if (type != null && !project.isA(type, 'PageController')) continue;
      final delta = switch (call.name) {
        'nextPage' => 1,
        'previousPage' => -1,
        _ => null,
      };
      _forward(
        found,
        target,
        call.node,
        delta: delta,
        page: delta == null ? call.at(0) : null,
        env: const Env(),
        depth: 0,
      );
    }
    final writes = _Writes();
    for (final unit in project.units) {
      unit.unit.accept(writes);
    }
    for (final (at, target, delta, value) in writes.found) {
      final holder = holderOf(target);
      if (holder == null || !_stepName.hasMatch(holder.$2)) continue;
      found.add(_Move(holder, at, delta: delta, to: _number(value)));
    }
    return found;
  }

  void _forward(
    List<_Move> found,
    Expression target,
    AstNode at, {
    required int? delta,
    required Expression? page,
    required Env env,
    required int depth,
  }) {
    // `void next(PageController c) => c.nextPage()`: the callers say which.
    if (target is SimpleIdentifier) {
      final declaration = analysis.resolver.lookup(target.name, target);
      if (declaration is ParameterDeclaration && depth < _maxForwarding) {
        final function = declaration.function;
        for (final call in analysis.calls.callersOf(function)) {
          // The same call may say which page: `change(controller, page: 2)`.
          final bound = env.bind(function, call);
          final given = bound
              .argument(declaration.parameter, function)
              .argument;
          if (given == null) continue;
          _forward(
            found,
            given,
            call.node,
            delta: delta,
            page: page,
            env: bound,
            depth: depth + 1,
          );
        }
        return;
      }
    }
    final holder = holderOf(target);
    if (holder != null) {
      found.add(_Move(holder, at, delta: delta, to: _number(page, env)));
    }
  }

  int? _number(Expression? e, [Env env = const Env()]) {
    if (e == null) return null;
    return int.tryParse(analysis.evaluator.text(e, env).text);
  }

  late final Map<String, List<ClassInfo>> _classesByOwner = () {
    final byOwner = <String, List<ClassInfo>>{};
    for (final cls in project.allClasses) {
      (byOwner[index.ownerWidget(cls.id)] ??= []).add(cls);
    }
    return byOwner;
  }();

  final Map<String, _Containers> _writtenIn = {};

  /// What the classes of widget [id] write; screens share most widgets.
  _Containers _written(String id) => _writtenIn.putIfAbsent(id, () {
    final collector = _Containers();
    for (final cls in _classesByOwner[id] ?? const <ClassInfo>[]) {
      cls.node.accept(collector);
    }
    return collector;
  });

  /// The page containers written in the classes of [widgets].
  List<_Container> containers(Set<String> widgets) {
    final found = <_Container>[];
    final collector = _Containers();
    for (final id in widgets) {
      final written = _written(id);
      collector.found.addAll(written.found);
      collector.switches.addAll(written.switches);
    }
    for (final (name, node) in collector.found) {
      final call = analysis.calls.callAt(node);
      if (call == null) continue;
      Expression? list;
      _Holder? holder;
      if (name == 'PageView') {
        holder = holderOf(call.named('controller'));
        list = call.named('children') ?? _built(call.named('itemBuilder'));
      } else if (name == 'IndexedStack') {
        holder = holderOf(call.named('index'));
        list = call.named('children');
      } else {
        holder = holderOf(call.named('currentStep'));
        list = call.named('steps');
      }
      final pages = _pages(list, 0);
      if (pages.length > 1) found.add(_Container(holder, pages));
    }
    for (final (scrutinee, cases) in collector.switches) {
      final holder = holderOf(scrutinee);
      if (holder == null || !_stepName.hasMatch(holder.$2)) continue;
      final pages = <(ClassInfo, Expression, int)>[];
      for (final (i, (label, value)) in cases.indexed) {
        final number = label == null ? null : _number(label);
        final screen = finder.find(value).screens.firstOrNull;
        if (screen != null) pages.add((screen, value, number ?? i));
      }
      if (pages.length > 1) found.add(_Container(holder, pages));
    }
    return found;
  }

  /// The list an item builder indexes, as in `pages[index]`.
  Expression? _built(Expression? builder) {
    if (builder is! FunctionExpression) return null;
    for (final e in returnedExpressions(builder.body)) {
      if (e is IndexExpression) return e.target;
    }
    return null;
  }

  List<(ClassInfo, Expression, int)> _pages(Expression? list, int depth) {
    if (list == null || depth > 3) return const [];
    if (list is ListLiteral) {
      final pages = <(ClassInfo, Expression, int)>[];
      for (final (i, element) in list.elements.indexed) {
        final value = switch (element) {
          Expression() => element,
          IfElement(thenElement: final Expression then) => then,
          _ => null,
        };
        if (value == null) continue;
        final step = analysis.calls.callAt(value);
        final body = step?.constructed == 'Step' || step?.name == 'Step'
            ? step!.named('content') ?? value
            : value;
        final screen = finder.find(body).screens.firstOrNull;
        if (screen != null) pages.add((screen, value, i));
      }
      return pages;
    }
    if (list is SimpleIdentifier) {
      final declaration = analysis.resolver.lookup(list.name, list);
      final values = switch (declaration) {
        LocalDeclaration() => declaration.values,
        FieldDeclarationRef(variable: final v) => [
          if (v.initializer != null) v.initializer!,
        ],
        FunctionRef() => returnedExpressions(declaration.function.body),
        _ => const <Expression>[],
      };
      for (final value in values) {
        final pages = _pages(value, depth + 1);
        if (pages.isNotEmpty) return pages;
      }
    }
    final call = analysis.calls.callAt(list);
    for (final function
        in call == null
            ? const <FunctionInfo>[]
            : analysis.calls.targets(call)) {
      for (final value in returnedExpressions(function.body)) {
        final pages = _pages(value, depth + 1);
        if (pages.isNotEmpty) return pages;
      }
    }
    return const [];
  }

  /// Adds the edges [move] makes in [container], one per page it starts from.
  void addEdges(
    ScreenSteps result,
    _Container container,
    _Move move,
    Map<(String, int), UnknownMove> unknown,
  ) {
    final function = project.enclosingFunction(move.at);
    final cls = project.enclosingClass(move.at);
    final file = project.unitOf(move.at).path;
    final line = project.lineOf(move.at);
    final method = cls == null
        ? function?.name ?? ''
        : '${cls.name}.${function?.name ?? ''}';
    final starts = _startPages(container, move, function);
    final edges = <(int?, int)>[];
    if (move.to != null) {
      for (final from in starts.isEmpty ? <int?>[null] : <int?>[...starts]) {
        edges.add((from, move.to!));
      }
    } else if (move.delta != null) {
      for (final from in starts) {
        edges.add((from, from + move.delta!));
      }
    }
    final last = container.pages.length;
    var added = false;
    for (final (from, to) in edges) {
      if (to < 0 || to >= last || from == to) continue;
      added = true;
      result.edges.add(
        StepEdge(
          from: from,
          to: to,
          method: method,
          file: file,
          line: line,
          condition: findEnclosingBranch(move.at).ifCondition,
        ),
      );
    }
    if (!added && edges.isEmpty) {
      unknown[(file, line)] = (
        widget: cls?.name ?? method,
        file: file,
        line: line,
        source: move.at.toSource(),
      );
    }
  }

  /// The pages whose controls can lead to [move].
  Set<int> _startPages(
    _Container container,
    _Move move,
    FunctionInfo? function,
  ) {
    final widgets = <String>{};
    final cls = project.enclosingClass(move.at);
    if (cls != null) widgets.add(index.ownerWidget(cls.id));
    for (final action
        in actions.reaching[function?.node] ?? const <UserAction>[]) {
      widgets.add(index.ownerWidget(action.widget.id));
    }
    return {
      for (final (page, _, i) in container.pages)
        if (_builds(page.id, widgets)) i,
    };
  }

  /// Whether [page] is, or is built from, one of [widgets].
  bool _builds(String page, Set<String> widgets) {
    final seen = <String>{};
    final queue = [page];
    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      if (!seen.add(current)) continue;
      if (widgets.contains(current)) return true;
      queue.addAll(index.composition[current] ?? const <String>{});
    }
    return false;
  }
}

/// Assignments and increments, with the value or step they apply.
class _Writes extends RecursiveAstVisitor<void> {
  final List<(AstNode, Expression, int?, Expression?)> found = [];

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final operator = node.operator.lexeme;
    final right = node.rightHandSide;
    final one = right is IntegerLiteral && right.value == 1;
    if (operator == '=') {
      found.add((node, node.leftHandSide, null, right));
    } else if (one && (operator == '+=' || operator == '-=')) {
      found.add((node, node.leftHandSide, operator == '+=' ? 1 : -1, null));
    }
    super.visitAssignmentExpression(node);
  }

  @override
  void visitPostfixExpression(PostfixExpression node) {
    final operator = node.operator.lexeme;
    if (operator == '++' || operator == '--') {
      found.add((node, node.operand, operator == '++' ? 1 : -1, null));
    }
    super.visitPostfixExpression(node);
  }
}

class _Containers extends RecursiveAstVisitor<void> {
  final List<(String, Expression)> found = [];
  final List<(Expression, List<(Expression?, Expression)>)> switches = [];

  static const Set<String> _names = {'PageView', 'IndexedStack', 'Stepper'};

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.realTarget?.toSource();
    final name = node.methodName.name;
    if (target == null && _names.contains(name)) {
      found.add((name, node));
    } else if (target == 'PageView') {
      found.add(('PageView', node));
    }
    super.visitMethodInvocation(node);
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    final name = node.constructorName.type.name.lexeme;
    if (_names.contains(name)) found.add((name, node));
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitSwitchExpression(SwitchExpression node) {
    switches.add((
      node.expression,
      [
        for (final c in node.cases)
          (_constant(c.guardedPattern.pattern), c.expression),
      ],
    ));
    super.visitSwitchExpression(node);
  }

  @override
  void visitSwitchStatement(SwitchStatement node) {
    final cases = <(Expression?, Expression)>[];
    for (final member in node.members) {
      final label = switch (member) {
        SwitchPatternCase() => _constant(member.guardedPattern.pattern),
        SwitchCase() => member.expression,
        _ => null,
      };
      for (final statement in member.statements) {
        if (statement is ReturnStatement && statement.expression != null) {
          cases.add((label, statement.expression!));
        }
      }
    }
    switches.add((node.expression, cases));
    super.visitSwitchStatement(node);
  }

  static Expression? _constant(DartPattern pattern) =>
      pattern is ConstantPattern ? pattern.expression : null;
}
