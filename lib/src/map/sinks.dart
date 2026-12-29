/// What API and storage detection share: the receiver of a call, its type and
/// the place a fact belongs to.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../types/analysis.dart';
import 'symbol_index.dart';

/// The receiver of [call], including the target of a cascade.
Expression? receiverOf(Call call) {
  final node = call.node;
  if (call.target != null) return call.target;
  if (node is MethodInvocation && node.isCascaded) return node.realTarget;
  return null;
}

/// The type a call runs on: the receiver's type, or the surrounding class or
/// extended type for an unqualified call.
String? receiverType(Analysis analysis, Call call) {
  final receiver = receiverOf(call);
  if (receiver != null) {
    if (receiver is SuperExpression) {
      return analysis.project.enclosingClass(call.node)?.superclass?.name;
    }
    if (receiver is SimpleIdentifier &&
        analysis.resolver.lookup(receiver.name, receiver) == null) {
      // A package class used statically.
      return analysis.resolver.typeOf(receiver)?.name ?? receiver.name;
    }
    return analysis.resolver.typeOf(receiver)?.name;
  }
  final cls = analysis.project.enclosingClass(call.node);
  if (cls == null) return null;
  // A function of the same name in the project is not a member of the type.
  if (analysis.calls.targets(call).isNotEmpty) return null;
  final node = cls.node;
  return node is ExtensionDeclaration
      ? TypeRef.of(node.onClause?.extendedType)?.name
      : cls.name;
}

/// The surrounding class and method, named as the map names them.
({String cls, String method, FunctionInfo? function}) ownerOf(
  Analysis analysis,
  SymbolIndex index,
  AstNode at,
) {
  final cls = analysis.project.enclosingClass(at);
  final function = analysis.project.enclosingFunction(at);
  if (cls != null) {
    final node = function?.node;
    final name = node is ConstructorDeclaration
        ? 'new${node.name == null ? '' : '.${node.name!.lexeme}'}'
        : function?.name ?? '';
    return (cls: cls.id, method: name, function: function);
  }
  if (function != null) {
    return (
      cls: analysis.project.idOf(function.name, function.unit),
      method: 'build',
      function: function,
    );
  }
  final variable = at.thisOrAncestorOfType<TopLevelVariableDeclaration>();
  final name = variable?.variables.variables.first.name.lexeme ?? '';
  return (cls: 'var:$name', method: 'build', function: null);
}
