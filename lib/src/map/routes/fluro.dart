/// Fluro: `router.define(path, handler: Handler(handlerFunc: ...))` and the
/// not-found handler.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'route_table.dart';

/// Adds Fluro routes.
void readFluro(RouteTable table) {
  final analysis = table.analysis;
  for (final call in analysis.calls.named('define')) {
    final handler = call.named('handler');
    final path = call.at(0);
    if (handler == null || path == null) continue;
    final value = analysis.evaluator.text(path).text;
    table.add(
      RouteEntry(
        screens: table.finder.find(handler).screens,
        system: 'fluro',
        at: call.node,
        path: value,
        name: value,
      ),
    );
  }
  for (final unit in analysis.project.units) {
    if (unit.importsPackage('fluro')) unit.unit.accept(_NotFound(table));
  }
}

class _NotFound extends RecursiveAstVisitor<void> {
  _NotFound(this.table);

  final RouteTable table;

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    if (node.leftHandSide.toSource().endsWith('notFoundHandler')) {
      table.add(
        RouteEntry(
          screens: table.finder.find(node.rightHandSide).screens,
          system: 'fluro not found',
          at: node,
        ),
      );
    }
    super.visitAssignmentExpression(node);
  }
}
