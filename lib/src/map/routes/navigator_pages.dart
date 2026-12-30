/// Navigator 2.0: a delegate that fills `Navigator(pages:)` by comparing the
/// entries of its stack to constants, `if (path == AppRoutes.settings)`.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../screen_like.dart';
import 'route_table.dart';

/// The system name of routes read here; their names are constants' sources.
const String navigatorPages = 'navigator pages';

final RegExp _constant = RegExp(r'^(\w+\.)?[A-Z]\w*\.\w+$');

/// Registers each constant a router delegate turns into a page.
void readNavigatorPages(RouteTable table) {
  final project = table.analysis.project;
  for (final cls in project.allClasses) {
    if (!project.isA(cls.name, 'RouterDelegate')) continue;
    cls.node.accept(_Branches(table));
  }
}

class _Branches extends RecursiveAstVisitor<void> {
  _Branches(this.table);

  final RouteTable table;

  void _add(Expression label, List<AstNode> bodies, AstNode at) {
    final name = label.toSource();
    if (!_constant.hasMatch(name)) return;
    final built = _Built();
    for (final body in bodies) {
      body.accept(built);
    }
    final project = table.analysis.project;
    table.add(
      RouteEntry(
        screens: {
          for (final e in built.expressions)
            ...table.finder
                .find(e)
                .screens
                .where(
                  (c) => c.name.endsWith('Route') || isPageLike(project, c),
                ),
        },
        system: navigatorPages,
        at: at,
        name: name,
      ),
    );
  }

  @override
  void visitIfStatement(IfStatement node) {
    _condition(node.expression, node.thenStatement);
    super.visitIfStatement(node);
  }

  @override
  void visitIfElement(IfElement node) {
    _condition(node.expression, node.thenElement);
    super.visitIfElement(node);
  }

  void _condition(Expression condition, AstNode then) {
    // `route.hasSameLocation(Routes.settings)`
    if (condition is MethodInvocation) {
      final arguments = condition.argumentList.arguments;
      if (arguments.length == 1) {
        _add(arguments.first.argumentExpression, [then], condition);
      }
      return;
    }
    if (condition is! BinaryExpression) return;
    if (condition.operator.lexeme == '||') {
      _condition(condition.leftOperand, then);
      _condition(condition.rightOperand, then);
    } else if (condition.operator.lexeme == '==') {
      _add(condition.leftOperand, [then], condition);
      _add(condition.rightOperand, [then], condition);
    }
  }

  @override
  void visitSwitchStatement(SwitchStatement node) {
    for (final member in node.members) {
      final label = switch (member) {
        SwitchPatternCase(
          guardedPattern: GuardedPattern(pattern: ConstantPattern p),
        ) =>
          p.expression,
        SwitchCase() => member.expression,
        _ => null,
      };
      if (label != null) _add(label, member.statements, member);
    }
    super.visitSwitchStatement(node);
  }
}

/// Every object built or call made in a branch.
class _Built extends RecursiveAstVisitor<void> {
  final List<Expression> expressions = [];

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    expressions.add(node);
    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    expressions.add(node);
    super.visitMethodInvocation(node);
  }
}
