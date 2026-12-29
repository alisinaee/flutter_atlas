/// `onGenerateRoute`: switches and `if`s on `settings.name`, including paths
/// split into segments.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../../types/analysis.dart';
import 'app_widgets.dart';
import 'route_table.dart';

/// Adds the routes of every function that takes `RouteSettings`, and of the
/// functions such a one hands the route name to.
void readGeneratedRoutes(RouteTable table) {
  final project = table.analysis.project;
  final functions = [
    ...project.functions.values.expand((f) => f),
    for (final cls in project.allClasses) ...cls.methods.values,
  ];
  final readers = <(FunctionBody, String, bool)>[];
  for (final function in functions) {
    final body = function.body;
    if (body == null) continue;
    for (final parameter
        in function.parameters?.parameters ?? <FormalParameter>[]) {
      if (TypeRef.of(parameter.type)?.name == 'RouteSettings') {
        readers.add((body, parameter.name!.lexeme, false));
      }
    }
  }
  // Closures written directly on `onGenerateRoute:`.
  for (final call in table.analysis.calls.calls) {
    final generator = call.named('onGenerateRoute');
    if (generator is! FunctionExpression) continue;
    final name =
        generator.parameters?.parameters.firstOrNull?.name?.lexeme;
    if (name != null) readers.add((generator.body, name, false));
  }
  _findDispatchers(table, readers);
  for (final (body, name, isName) in readers) {
    _Reader(table, name, isName: isName)
      ..read(body)
      ..guards(body);
  }
}

/// Adds to [readers] the functions that are given the route name and choose a
/// page by it. Their pages belong to single names, so whoever calls them does
/// not show all of them.
void _findDispatchers(
  RouteTable table,
  List<(FunctionBody, String, bool)> readers,
) {
  for (var i = 0; i < readers.length; i++) {
    final (body, name, isName) = readers[i];
    final passed = _Passed(_Reader(table, name, isName: isName));
    body.accept(passed);
    table.finder.keyedByName.addAll(passed.lookups);
    for (final (function, parameter) in passed.handed) {
      final inner = function.body;
      if (inner == null || table.finder.keyedByName.contains(function.node)) {
        continue;
      }
      final probe = _Chooses(_Reader(table, parameter, isName: true));
      inner.accept(probe);
      if (!probe.chooses) continue;
      table.finder.keyedByName.add(function.node);
      // A function that takes the settings is read already.
      readers.add((inner, parameter, true));
    }
  }
}

/// Where a reader hands the route name on, or looks something up by it.
class _Passed extends RecursiveAstVisitor<void> {
  _Passed(this.reader);

  final _Reader reader;
  final List<(FunctionInfo, String)> handed = [];
  final Set<AstNode> lookups = {};

  @override
  void visitMethodInvocation(MethodInvocation node) {
    super.visitMethodInvocation(node);
    final analysis = reader.table.analysis;
    final call = analysis.calls.callAt(node);
    if (call == null) return;
    var position = 0;
    for (final argument in node.argumentList.arguments) {
      final label = argument is NamedArgument ? argument.name.lexeme : null;
      final subject = reader._subject(argument.argumentExpression);
      final at = label == null ? position++ : null;
      if (subject == null || subject.split || subject.segment != 0) continue;
      for (final function in analysis.calls.targets(call)) {
        final parameters = function.parameters?.parameters;
        if (parameters == null) continue;
        final positional = [
          for (final p in parameters)
            if (!p.isNamed) p,
        ];
        final parameter = label != null
            ? parameters.where((p) => p.name?.lexeme == label).firstOrNull
            : at! < positional.length
                ? positional[at]
                : null;
        final name = parameter?.name?.lexeme;
        if (name != null) handed.add((function, name));
      }
    }
  }

  @override
  void visitIndexExpression(IndexExpression node) {
    final index = reader._subject(node.index);
    if (index != null && !index.split) lookups.add(node);
    super.visitIndexExpression(node);
  }
}

/// Whether a function picks what to show by the route name.
class _Chooses extends RecursiveAstVisitor<void> {
  _Chooses(this.reader);

  final _Reader reader;
  final Set<String> _compared = {};
  bool _switches = false;

  bool get chooses => _switches || _compared.length > 1;

  @override
  void visitSwitchStatement(SwitchStatement node) {
    if (reader._subject(node.expression) != null) _switches = true;
    super.visitSwitchStatement(node);
  }

  @override
  void visitSwitchExpression(SwitchExpression node) {
    if (reader._subject(node.expression) != null) _switches = true;
    super.visitSwitchExpression(node);
  }

  @override
  void visitIndexExpression(IndexExpression node) {
    if (reader._subject(node.index) != null) _switches = true;
    super.visitIndexExpression(node);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    if (node.operator.lexeme == '==') {
      if (reader._subject(node.leftOperand) != null) {
        _compared.add(node.rightOperand.toSource());
      } else if (reader._subject(node.rightOperand) != null) {
        _compared.add(node.leftOperand.toSource());
      }
    }
    super.visitBinaryExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'startsWith' &&
        reader._subject(node.realTarget) != null) {
      _compared.add(node.argumentList.toSource());
    }
    super.visitMethodInvocation(node);
  }
}

/// How a switch subject relates to the route name.
typedef _Subject = ({int segment, bool split});

class _Reader extends RecursiveAstVisitor<void> {
  _Reader(this.table, this.settings, {this.isName = false});

  final RouteTable table;
  final String settings;

  /// Whether [settings] is the route name itself rather than the settings.
  final bool isName;

  void read(FunctionBody body) => body.accept(this);

  /// A page returned early for a reason that has nothing to do with the name,
  /// `if (session == null) return ...`, is shown under that condition.
  void guards(FunctionBody body) {
    if (isName || body is! BlockFunctionBody) return;
    // Only what comes before anything looks at the name is a guard.
    for (final statement in body.block.statements) {
      if (statement is! IfStatement) break;
      final condition = statement.expression.toSource();
      if (RegExp('\\b$settings\\b').hasMatch(condition)) continue;
      final shown = _Shown();
      statement.thenStatement.accept(shown);
      final screens = <ClassInfo>{
        for (final e in shown.shown) ...table.finder.find(e).screens,
      };
      if (screens.length != 1) continue;
      table.starts.add(
        AppStart(statement, screens, 'route guard', condition: condition),
      );
    }
  }

  /// Whether [e] is the route name, or derived from it.
  _Subject? _subject(Expression? e, [int depth = 0]) {
    if (e == null || depth > 6) return null;
    final next = depth + 1;
    switch (e) {
      case PrefixedIdentifier():
        if (e.prefix.name == settings && e.identifier.name == 'name') {
          return (segment: 0, split: false);
        }
        return _member(e.prefix, e.identifier.name, next);
      case PropertyAccess():
        final target = e.realTarget;
        if (target is SimpleIdentifier &&
            target.name == settings &&
            e.propertyName.name == 'name') {
          return (segment: 0, split: false);
        }
        return _member(target, e.propertyName.name, next);
      case PostfixExpression():
        return _subject(e.operand, next);
      case ParenthesizedExpression():
        return _subject(e.expression, next);
      case BinaryExpression():
        return e.operator.lexeme == '??'
            ? _subject(e.leftOperand, next)
            : null;
      case IndexExpression():
        final list = _subject(e.realTarget, next);
        final index = e.index;
        return list != null && list.split && index is IntegerLiteral
            ? (segment: index.value ?? 0, split: false)
            : null;
      case MethodInvocation():
        if (e.methodName.name == 'split') {
          return _subject(e.realTarget, next) == null
              ? null
              : (segment: 0, split: true);
        }
        final argument =
            e.argumentList.arguments.firstOrNull?.argumentExpression;
        return _subject(argument, next) ?? _subject(e.realTarget, next);
      case SimpleIdentifier():
        if (isName && e.name == settings) return (segment: 0, split: false);
        final declaration =
            table.analysis.resolver.lookup(e.name, e);
        if (declaration is! LocalDeclaration) return null;
        for (final value in declaration.values) {
          final found = _subject(value, next);
          if (found != null) return found;
        }
        return null;
      default:
        return null;
    }
  }

  _Subject? _member(Expression target, String name, int depth) {
    final base = _subject(target, depth);
    if (base == null) return null;
    // `Uri.parse(settings.name).pathSegments` counts from the first segment.
    if (name == 'pathSegments') return (segment: 1, split: true);
    return name == 'path' ? base : null;
  }

  /// Route path for a [value] compared with [subject].
  (String, bool) _path(_Subject subject, String value, bool splitSource) {
    if (subject.segment == 0) return (value, false);
    // `name.split('/')` has an empty first element, `pathSegments` has not.
    final skipped = subject.segment - 1;
    return ('/${'*/' * skipped}$value', true);
  }

  void _add(Expression label, _Subject subject, List<AstNode> bodies,
      AstNode at, {bool starts = false}) {
    final value = table.analysis.evaluator.text(label);
    if (value.isUnknown) return;
    final collector = _Shown();
    for (final body in bodies) {
      body.accept(collector);
    }
    final screens = <ClassInfo>{
      for (final e in collector.shown) ...table.finder.find(e).screens,
    };
    final (path, prefix) = _path(subject, value.text, subject.split);
    String? argument;
    for (final body in bodies) {
      argument ??= RouteTable.argumentType(body);
    }
    table.add(RouteEntry(
      screens: screens,
      system: 'onGenerateRoute',
      at: at,
      path: path,
      name: subject.segment == 0 ? value.text : null,
      prefix: prefix || starts && path.split('/').any((s) => s.isNotEmpty),
      argument: argument,
    ));
  }

  @override
  void visitSwitchStatement(SwitchStatement node) {
    final subject = _subject(node.expression);
    if (subject != null) {
      var waiting = <(Expression, AstNode)>[];
      for (final member in node.members) {
        final label = switch (member) {
          SwitchPatternCase(
            guardedPattern: GuardedPattern(pattern: ConstantPattern p)
          ) =>
            p.expression,
          SwitchCase() => member.expression,
          _ => null,
        };
        if (label != null) waiting.add((label, member));
        if (member is SwitchDefault) _fallback(member.statements, member);
        if (member.statements.isEmpty) continue;
        for (final (expression, at) in waiting) {
          _add(expression, subject, member.statements, at);
        }
        waiting = [];
      }
    }
    super.visitSwitchStatement(node);
  }

  /// What is shown for a name no case knows.
  void _fallback(List<AstNode> bodies, AstNode at) {
    final collector = _Shown();
    for (final body in bodies) {
      body.accept(collector);
    }
    final screens = <ClassInfo>{
      for (final e in collector.shown) ...table.finder.find(e).screens,
    };
    if (screens.isNotEmpty) {
      table.starts.add(AppStart(at, screens, 'unknown route'));
    }
  }

  @override
  void visitSwitchExpression(SwitchExpression node) {
    final subject = _subject(node.expression);
    if (subject != null) {
      for (final c in node.cases) {
        final pattern = c.guardedPattern.pattern;
        final labels = pattern is LogicalOrPattern
            ? [pattern.leftOperand, pattern.rightOperand]
            : [pattern];
        for (final label in labels) {
          if (label is ConstantPattern) {
            _add(label.expression, subject, [c.expression], c);
          }
        }
      }
    }
    super.visitSwitchExpression(node);
  }

  @override
  void visitIfStatement(IfStatement node) {
    _condition(node.expression, node.thenStatement);
    super.visitIfStatement(node);
  }

  void _condition(Expression condition, Statement then) {
    if (condition is BinaryExpression) {
      final operator = condition.operator.lexeme;
      if (operator == '||' || operator == '&&') {
        _condition(condition.leftOperand, then);
        _condition(condition.rightOperand, then);
      } else if (operator == '==') {
        final left = _subject(condition.leftOperand);
        final right = _subject(condition.rightOperand);
        if (left != null) {
          _add(condition.rightOperand, left, [then], condition);
        } else if (right != null) {
          _add(condition.leftOperand, right, [then], condition);
        }
      }
    } else if (condition is MethodInvocation &&
        condition.methodName.name == 'startsWith') {
      final subject = _subject(condition.realTarget);
      final argument =
          condition.argumentList.arguments.firstOrNull?.argumentExpression;
      if (subject != null && argument != null) {
        _add(argument, subject, [then], condition, starts: true);
      }
    }
  }

  /// `routes[settings.name]`: a table looked up by name.
  @override
  void visitIndexExpression(IndexExpression node) {
    final index = _subject(node.index);
    if (index != null && !index.split && node.target != null) {
      readRouteMap(table, node.target!, const Env(), 0);
    }
    super.visitIndexExpression(node);
  }
}

/// Expressions a branch returns or stores for returning later.
class _Shown extends RecursiveAstVisitor<void> {
  final List<Expression> shown = [];

  @override
  void visitReturnStatement(ReturnStatement node) {
    if (node.expression != null) shown.add(node.expression!);
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    shown.add(node.rightHandSide);
  }

  @override
  void visitFunctionExpression(FunctionExpression node) {}

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    // A bare expression, as in a `switch` expression case.
    if (node.parent is SwitchExpressionCase) shown.add(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.parent is SwitchExpressionCase) shown.add(node);
  }
}
