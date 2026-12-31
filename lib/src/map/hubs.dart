/// Page routers: one function that opens different pages depending on a value,
/// often one the server sends.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../types/analysis.dart';
import 'actions.dart';
import 'nav_calls.dart';
import 'page_openers.dart';
import 'routes/route_table.dart';
import 'symbol_index.dart';

/// One page a hub opens, and the value that selects it.
class HubOpen {
  const HubOpen(this.screen, this.value, this.file, this.line);

  final String screen;
  final String value;
  final String file;
  final int line;
}

/// A screen from which a hub is reached, and where.
typedef HubSource = ({String screen, String file, int line});

/// A function that picks the next page by a value.
class Hub {
  Hub({
    required this.name,
    required this.file,
    required this.line,
    required this.on,
    required this.opens,
  });

  /// `Class.method`, or the name of a top-level function.
  final String name;
  final String file;
  final int line;

  /// The expression whose value chooses the page.
  final String on;

  /// In source order of the cases.
  final List<HubOpen> opens;

  /// Screens that can reach the function, with the place that leads there.
  final List<HubSource> fromAt = [];

  List<String> get from => [for (final source in fromAt) source.screen];

  /// The navigations, as `(file, line)`, that this hub stands for.
  final Set<(String, int)> sites = {};
}

/// The least number of different pages that makes a function a router.
const int _minPages = 3;
const int _maxBranchDepth = 2;
const int _maxCallerDepth = 6;

/// One branch: the value compared with, and the code that runs for it.
typedef _Branch = ({String on, String value, AstNode body});

/// Finds every page router. [owners] maps a widget to the screens showing it
/// and [holderScreens] a state holder to the screens using it. `unread` holds
/// the calls in a router whose page depends on a value it only passes on.
({List<Hub> hubs, Set<Expression> unread}) findHubs({
  required Analysis analysis,
  required SymbolIndex index,
  required RouteTable table,
  required NavCalls navigation,
  required UserActions actions,
  required Map<String, List<String>> owners,
  required Map<String, List<String>> holderScreens,
  required Set<String> screens,
}) {
  final finder = _Hubs(analysis, index, table, navigation, screens);
  final hubs = [...finder.fromBranches(), ...finder.fromMaps()];
  for (final entry in finder.functions.entries) {
    finder.sources(entry.key, entry.value, actions, owners, holderScreens);
  }
  hubs.sort((a, b) {
    final byFile = a.file.compareTo(b.file);
    return byFile != 0 ? byFile : a.line.compareTo(b.line);
  });
  return (hubs: hubs, unread: finder.unread);
}

class _Hubs {
  _Hubs(this.analysis, this.index, this.table, this.navigation, this.screens) {
    for (final site in navigation.sites) {
      final function = project.enclosingFunction(site.at);
      if (function != null && site.targets.isNotEmpty) {
        (_sites[function.node] ??= []).add(site);
      }
    }
  }

  final Analysis analysis;
  final SymbolIndex index;
  final RouteTable table;
  final NavCalls navigation;
  final Set<String> screens;
  final Map<AstNode, List<NavSite>> _sites = {};

  /// The function each found hub is.
  final Map<Hub, FunctionInfo> functions = {};

  /// Calls of a function that picks the page itself, so that the call alone
  /// does not say which one opens.
  final Set<Expression> unread = {};

  Project get project => analysis.project;

  /// Whether [function] itself opens any of several pages.
  bool _isChooser(FunctionInfo function) =>
      {
        for (final site in _sites[function.node] ?? const <NavSite>[])
          ...site.targets,
      }.length >=
      _minPages;

  List<Hub> fromBranches() {
    final collector = _Branches();
    for (final unit in project.units) {
      unit.unit.accept(collector);
    }
    final grouped = <(AstNode, String), List<_Branch>>{};
    final byNode = <AstNode, FunctionInfo>{};
    for (final branch in collector.found) {
      final function = project.enclosingFunction(branch.body);
      if (function == null) continue;
      byNode[function.node] = function;
      (grouped[(function.node, branch.on)] ??= []).add(branch);
    }
    final hubs = <Hub>[];
    for (final MapEntry(:key, :value) in grouped.entries) {
      final opens = <HubOpen>[];
      final covered = <(String, int)>{};
      value.sort((a, b) => a.body.offset.compareTo(b.body.offset));
      for (final branch in value) {
        final seen = <String>{};
        for (final (site, at) in _navigationIn(branch.body, 0, {})) {
          // A link written in another function has a line of its own to keep.
          if (identical(site.at, at)) covered.add(_place(site.at));
          for (final target in site.targets) {
            if (!screens.contains(target.id) || !seen.add(target.id)) continue;
            final (file, line) = _place(at);
            opens.add(HubOpen(target.id, branch.value, file, line));
          }
        }
      }
      _choices(key.$1, value, opens, covered);
      _add(hubs, byNode[key.$1]!, key.$2, opens, covered);
    }
    return hubs;
  }

  /// Adds the pages chosen inside one navigation:
  /// `push(Route(builder: (_) => switch (page) { .. }))`.
  void _choices(
    AstNode function,
    List<_Branch> branches,
    List<HubOpen> opens,
    Set<(String, int)> covered,
  ) {
    for (final site in _sites[function] ?? const <NavSite>[]) {
      if (site.targets.length < _minPages) continue;
      for (final branch in branches) {
        final body = branch.body;
        final inside = body.offset > site.at.offset && body.end <= site.at.end;
        if (!inside || body is! Expression) continue;
        final (file, line) = _place(body);
        for (final page in table.finder.find(body).screens) {
          if (!screens.contains(page.id)) continue;
          opens.add(HubOpen(page.id, branch.value, file, line));
          covered.add(_place(site.at));
        }
      }
    }
  }

  void _add(
    List<Hub> hubs,
    FunctionInfo function,
    String on,
    List<HubOpen> opens,
    Set<(String, int)> covered,
  ) {
    // Several values have to choose: a success and failure pair that both
    // end in the same router is not one.
    if ({for (final open in opens) open.screen}.length < _minPages ||
        {for (final open in opens) open.value}.length < _minPages) {
      return;
    }
    final owner = function.owner?.name;
    final (file, line) = _place(function.node);
    final hub = Hub(
      name: owner == null ? function.name : '$owner.${function.name}',
      file: file,
      line: line,
      on: on,
      opens: opens,
    )..sites.addAll(covered);
    hubs.add(hub);
    functions[hub] = function;
  }

  (String, int) _place(AstNode node) =>
      (project.unitOf(node).path, project.lineOf(node));

  /// The navigation run by [node], directly or through project functions, with
  /// the place inside [node] that leads to it.
  Iterable<(NavSite, AstNode)> _navigationIn(
    AstNode node,
    int depth,
    Set<AstNode> seen,
  ) sync* {
    final function = project.enclosingFunction(node);
    for (final site in _sites[function?.node] ?? const <NavSite>[]) {
      if (site.at.offset >= node.offset && site.at.end <= node.end) {
        yield (site, site.at);
      }
    }
    if (depth >= _maxBranchDepth) return;
    final invocations = _Invocations();
    node.accept(invocations);
    for (final invocation in invocations.found) {
      final call = analysis.calls.callAt(invocation);
      // A pop-up is no page, whatever the navigator wraps it in.
      if (call == null || popupKind(call.name) != null) continue;
      for (final target in analysis.calls.targets(call)) {
        final body = target.body;
        // A page that opens itself was read at [invocation] already.
        if (navigation.followed.contains(target.node)) continue;
        if (body == null || !seen.add(target.node)) continue;
        // It chooses again, by a value this branch does not tell.
        if (_isChooser(target)) {
          unread.add(invocation);
          continue;
        }
        for (final (site, _) in _navigationIn(body, depth + 1, seen)) {
          yield (site, invocation);
        }
      }
    }
  }

  /// Maps from a value to a page, used by a function that navigates.
  List<Hub> fromMaps() {
    final collector = _Maps();
    for (final unit in project.units) {
      unit.unit.accept(collector);
    }
    final hubs = <Hub>[];
    for (final map in collector.found) {
      final variable = map.parent;
      final name = variable is VariableDeclaration
          ? variable.name.lexeme
          : null;
      final uses = [
        for (final MapEntry(:key, :value) in _sites.entries)
          if (name != null &&
              RegExp('\\b$name\\b!?\\[').hasMatch(key.toSource()))
            value.first,
      ];
      for (final use in uses) {
        final function = project.enclosingFunction(use.at)!;
        final opens = <HubOpen>[];
        for (final entry in map.elements.whereType<MapLiteralEntry>()) {
          final value = _label(entry.key);
          if (value.startsWith('/')) continue;
          for (final target in table.finder.find(entry.value).screens) {
            if (!screens.contains(target.id)) continue;
            final (file, line) = _place(entry);
            opens.add(HubOpen(target.id, value, file, line));
          }
        }
        final index = RegExp(
          '\\b$name\\b!?\\[([^\\]]*)\\]',
        ).firstMatch(function.node.toSource());
        _add(hubs, function, index?[1] ?? name!, opens, {_place(use.at)});
      }
    }
    return hubs;
  }

  /// The places that run [function]: calls, tear-offs such as
  /// `onTap: Util.open`, and for a widget no screen is known to contain, the
  /// places that build it.
  Iterable<AstNode> _uses(FunctionInfo function, ClassInfo? cls) sync* {
    for (final call in analysis.calls.callersOf(function.node)) {
      yield call.node;
    }
    if (function.isStatic) {
      for (final read in analysis.memberReads({function.name})) {
        if (read.target.toSource() == function.owner?.name) yield read.node;
      }
    }
    if (cls == null || !project.isWidget(cls)) return;
    for (final call in analysis.calls.named(cls.name)) {
      if (call.constructed != null) yield call.node;
    }
  }

  /// Fills in the screens from which [function] can be reached.
  void sources(
    Hub hub,
    FunctionInfo function,
    UserActions actions,
    Map<String, List<String>> owners,
    Map<String, List<String>> holderScreens,
  ) {
    final found = <String, HubSource>{};
    void add(Iterable<String> from, AstNode at) {
      final (file, line) = _place(at);
      for (final screen in from) {
        found[screen] ??= (screen: screen, file: file, line: line);
      }
    }

    final queue = <(FunctionInfo, AstNode, int)>[(function, function.node, 0)];
    final seen = <AstNode>{};
    for (var i = 0; i < queue.length; i++) {
      final (current, at, depth) = queue[i];
      if (!seen.add(current.node)) continue;
      final cls = project.enclosingClass(current.node);
      final widget = cls == null ? null : owners[index.ownerWidget(cls.id)];
      if (widget != null) {
        add(widget, at);
        continue;
      }
      final taps = [
        for (final a in actions.reaching[current.node] ?? const <UserAction>[])
          if (a.callback != null) a,
      ];
      for (final tap in taps) {
        add(owners[index.ownerWidget(tap.widget.id)] ?? const [], tap.at);
      }
      if (taps.isNotEmpty || depth >= _maxCallerDepth) continue;
      for (final use in _uses(current, cls)) {
        final caller = project.enclosingFunction(use);
        if (caller != null) queue.add((caller, use, depth + 1));
      }
    }
    final holder = function.owner?.id;
    if (found.isEmpty) add(holderScreens[holder] ?? const [], function.node);
    hub.fromAt.addAll(found.values);
  }
}

/// The text of a value compared with: a string's content, otherwise its source.
String _label(Expression e) =>
    e is SimpleStringLiteral ? e.value : e.toSource();

/// Whether [e] is a constant a value can be compared with.
bool _isConstant(Expression e) {
  if (e is Literal) return e is! NullLiteral && e is! BooleanLiteral;
  final source = e.toSource();
  return RegExp(
    r'^(\w+\.)?[A-Z]\w*\.\w+(\.\w+)?$|^\.\w+$|^[A-Z][A-Z0-9_]+$',
  ).hasMatch(source);
}

/// `x == 'a' || x == 'b'` as the subject and its values.
(String, List<String>)? _comparison(Expression e) {
  if (e is ParenthesizedExpression) return _comparison(e.expression);
  if (e is! BinaryExpression) return null;
  final operator = e.operator.lexeme;
  if (operator == '||') {
    final left = _comparison(e.leftOperand);
    final right = _comparison(e.rightOperand);
    if (left == null || right == null || left.$1 != right.$1) return null;
    return (left.$1, [...left.$2, ...right.$2]);
  }
  if (operator == '&&') {
    return _comparison(e.leftOperand) ?? _comparison(e.rightOperand);
  }
  if (operator != '==') return null;
  final (left, right) = (e.leftOperand, e.rightOperand);
  if (_isConstant(right)) return (left.toSource(), [_label(right)]);
  if (_isConstant(left)) return (right.toSource(), [_label(left)]);
  return null;
}

class _Branches extends RecursiveAstVisitor<void> {
  final List<_Branch> found = [];

  @override
  void visitSwitchStatement(SwitchStatement node) {
    final on = node.expression.toSource();
    // Cases with no body of their own run the next one.
    final waiting = <String>[];
    for (final member in node.members) {
      final value = switch (member) {
        SwitchPatternCase() => member.guardedPattern.pattern.toSource(),
        SwitchCase() => member.expression.toSource(),
        _ => 'default',
      };
      waiting.add(value.replaceAll(RegExp('^[\'"]|[\'"]\$'), ''));
      if (member.statements.isEmpty) continue;
      for (final statement in member.statements) {
        found.add((on: on, value: waiting.join(' | '), body: statement));
      }
      waiting.clear();
    }
    super.visitSwitchStatement(node);
  }

  @override
  void visitSwitchExpression(SwitchExpression node) {
    final on = node.expression.toSource();
    for (final c in node.cases) {
      final value = c.guardedPattern.pattern.toSource().replaceAll(
        RegExp('^[\'"]|[\'"]\$'),
        '',
      );
      found.add((on: on, value: value, body: c.expression));
    }
    super.visitSwitchExpression(node);
  }

  void _if(Expression condition, AstNode body) {
    final compared = _comparison(condition);
    if (compared == null) return;
    found.add((on: compared.$1, value: compared.$2.join(' | '), body: body));
  }

  @override
  void visitIfStatement(IfStatement node) {
    _if(node.expression, node.thenStatement);
    super.visitIfStatement(node);
  }

  @override
  void visitIfElement(IfElement node) {
    _if(node.expression, node.thenElement);
    super.visitIfElement(node);
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    _if(node.condition, node.thenExpression);
    super.visitConditionalExpression(node);
  }
}

class _Invocations extends RecursiveAstVisitor<void> {
  final List<Expression> found = [];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    found.add(node);
    super.visitMethodInvocation(node);
  }
}

class _Maps extends RecursiveAstVisitor<void> {
  final List<SetOrMapLiteral> found = [];

  @override
  void visitSetOrMapLiteral(SetOrMapLiteral node) {
    final entries = node.elements.whereType<MapLiteralEntry>().length;
    if (entries >= _minPages) found.add(node);
    super.visitSetOrMapLiteral(node);
  }
}
