/// Classifies string literals by the syntactic slot in which they appear.
library;

import 'package:analyzer/dart/ast/ast.dart';

import 'ast_helpers.dart';
import 'ir_models.dart';

const List<String> _passthroughBinaryOperators = ['+', '??'];

/// Extracts a [StringLiteralIr] for [node], or returns `null` if it should be skipped.
StringLiteralIr? extractStringSlot(
  StringLiteral node, {
  required int line,
  required String? className,
  required String? methodName,
}) {
  final parent = node.parent;
  if (parent is AdjacentStrings ||
      parent is Directive ||
      parent is StringInterpolation) {
    return null;
  }

  AstNode current = node;
  String? arg;
  String? call;
  var isReturn = false;
  var bind = '';

  for (
    AstNode? ancestor = parent;
    ancestor != null;
    current = ancestor, ancestor = ancestor.parent
  ) {
    if (ancestor is NamedArgument) {
      arg ??= ancestor.name.lexeme;
      continue;
    }
    if (ancestor is ArgumentList) {
      if (arg == null && !identical(ancestor.arguments.first, current)) {
        final index = _indexOfIdentical(ancestor.arguments, current);
        arg = '#$index';
      }
      call = _callSiteName(ancestor.parent);
      break;
    }
    if (ancestor is ReturnStatement || ancestor is ExpressionFunctionBody) {
      isReturn = true;
      if (ancestor is ReturnStatement) {
        current = ancestor;
      }
      continue;
    }
    if (ancestor is VariableDeclaration) {
      bind = ancestor.name.lexeme;
      break;
    }
    if (ancestor is AssignmentExpression) {
      bind = ancestor.leftHandSide.toSource();
      break;
    }
    if (ancestor is IndexExpression ||
        ancestor is MapLiteralEntry ||
        ancestor is ThrowExpression ||
        ancestor is MethodDeclaration ||
        ancestor is FunctionDeclaration ||
        ancestor is ClassDeclaration) {
      break;
    }
    if (!isReturn &&
            (ancestor is IfStatement ||
                ancestor is SwitchCase ||
                ancestor is SwitchPatternCase) ||
        ancestor is ConditionalExpression &&
            identical(ancestor.condition, current)) {
      break;
    }
    if (ancestor is BinaryExpression &&
        !_passthroughBinaryOperators.contains(ancestor.operator.lexeme)) {
      return null;
    }
  }

  final value = extractStringLiteral(node) ?? node.toSource();
  return StringLiteralIr(
    value: truncateNormalized(value, 160),
    line: line,
    arg: arg,
    call: call,
    isReturn: isReturn,
    bind: bind,
    className: className,
    methodName: methodName,
  );
}

int _indexOfIdentical(NodeList<Argument> arguments, AstNode target) {
  for (var i = 0; i < arguments.length; i++) {
    if (identical(arguments[i], target)) {
      return i;
    }
  }
  return -1;
}

String _callSiteName(AstNode? callNode) {
  if (callNode is MethodInvocation) {
    final targetPrefix = callNode.realTarget == null
        ? ''
        : '${truncateNormalized(callNode.realTarget!.toSource(), 40)}.';
    return '$targetPrefix${callNode.methodName.name}';
  }
  if (callNode is InstanceCreationExpression) {
    return callNode.constructorName.toSource();
  }
  return 'call';
}
