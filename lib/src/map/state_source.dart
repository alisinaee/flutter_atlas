/// State that does not live in a state holder class alone: signals and the
/// like. A source says what holds it, what writes it and who watches it, in
/// the same terms as holder classes and their methods.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../types/analysis.dart';
import 'state_holders.dart';

/// A change of state written in code, such as `count.value++`.
class StateWrite {
  const StateWrite(this.holder, this.method, this.detail, {this.event});

  /// The id of the holder that changes.
  final String holder;

  /// What the write is called in place of a method, such as `value=`.
  final String method;

  /// The new state as the source writes it.
  final String detail;

  /// The action that is sent, for stores that take actions.
  final String? event;
}

/// One kind of state found in the project.
abstract class StateSource {
  /// Holders that are not classes of the project.
  Iterable<LogicHolder> get holders => const [];

  /// The write [node] makes, or `null`.
  StateWrite? writeAt(AstNode node) => null;

  /// Widgets that rebuild with a holder.
  Iterable<StateObserver> get observers => const [];

  /// Writes made by the methods of holder classes, keyed by class and method.
  Map<(String, String), List<({int line, String detail})>> get methodWrites =>
      const {};
}

/// The object whose `.value` [node] changes, with the change as written.
({Expression target, String detail})? valueWrite(AstNode node) {
  final (Expression, String)? write = switch (node) {
    AssignmentExpression(:final leftHandSide) => (
      leftHandSide,
      node.rightHandSide.toSource(),
    ),
    PostfixExpression(:final operand, :final operator)
        when operator.lexeme != '!' =>
      (operand, node.toSource()),
    PrefixExpression(:final operand, :final operator)
        when operator.lexeme == '++' || operator.lexeme == '--' =>
      (operand, node.toSource()),
    _ => null,
  };
  final target = switch (write?.$1) {
    PrefixedIdentifier(:final prefix, :final identifier)
        when identifier.name == 'value' =>
      prefix as Expression,
    PropertyAccess(:final realTarget, :final propertyName)
        when propertyName.name == 'value' =>
      realTarget,
    _ => null,
  };
  return target == null ? null : (target: target, detail: write!.$2);
}

/// The class of the action [argument] sends.
String? actionName(Analysis analysis, Expression argument) =>
    analysis.calls.callAt(argument)?.constructed ??
    analysis.resolver.typeOf(argument)?.name;
