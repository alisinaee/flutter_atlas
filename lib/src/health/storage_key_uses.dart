import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import 'context.dart';

/// Which of [keys] the sources mention anywhere other than in a read or delete.
///
/// Such a mention may be a write through a wrapper the map does not know, so
/// the key cannot be called "never written".
Set<String> keysUsedBeyondReads(RuleContext context, Set<String> keys) {
  final units = [
    for (final file in context.ir)
      ?context.parseFile(asString(file['f']) ?? '')?.unit,
  ];
  final used = <String>{};
  // Constants that hold a key, by name, so their uses can be checked too.
  final constants = <String, String>{};
  for (final unit in units) {
    unit.accept(_LiteralVisitor(keys, constants, used));
  }
  for (final unit in units) {
    unit.accept(_ConstantUseVisitor(constants, used));
  }
  return used;
}

const Set<String> _harmlessCalls = {
  'getString',
  'getInt',
  'getBool',
  'getDouble',
  'getStringList',
  'get',
  'read',
  'containsKey',
  'remove',
  'delete',
};

bool _isReadOrDelete(Expression expr) {
  AstNode? parent = expr.parent;
  if (parent is NamedArgument) parent = parent.parent;
  if (parent is! ArgumentList) return false;
  final call = parent.parent;
  return call is MethodInvocation &&
      _harmlessCalls.contains(call.methodName.name);
}

class _LiteralVisitor extends RecursiveAstVisitor<void> {
  _LiteralVisitor(this.keys, this.constants, this.used);

  final Set<String> keys;
  final Map<String, String> constants;
  final Set<String> used;

  @override
  void visitSimpleStringLiteral(SimpleStringLiteral node) {
    final key = node.value;
    if (!keys.contains(key)) return;
    final parent = node.parent;
    if (parent is VariableDeclaration) {
      constants[parent.name.lexeme] = key;
    } else if (!_isReadOrDelete(node)) {
      used.add(key);
    }
  }
}

class _ConstantUseVisitor extends RecursiveAstVisitor<void> {
  _ConstantUseVisitor(this.constants, this.used);

  final Map<String, String> constants;
  final Set<String> used;

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final key = constants[node.name];
    if (key == null || node.inDeclarationContext()) return;
    Expression use = node;
    final parent = node.parent;
    if (parent is PrefixedIdentifier && parent.identifier == node) use = parent;
    if (parent is PropertyAccess && parent.propertyName == node) use = parent;
    if (!_isReadOrDelete(use)) used.add(key);
  }
}
