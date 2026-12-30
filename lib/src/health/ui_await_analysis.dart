import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/token.dart';
import 'package:analyzer/dart/ast/visitor.dart';

class AwaitViolation {
  const AwaitViolation(this.awaitLine, this.useLine);

  final int awaitLine;
  final int useLine;
}

class AsyncBlockAnalyzer {
  AsyncBlockAnalyzer({
    required this.contextNames,
    required this.allowBareMounted,
    required this.lineOf,
    Set<String>? guardNames,
    this.memberUsesOnly = false,
  }) : guardNames = guardNames ?? contextNames;

  /// Names whose use after an await is a violation.
  final Set<String> contextNames;

  /// Names whose `.mounted` guards a use.
  final Set<String> guardNames;

  /// Whether only member access (`x.foo`) counts as a use.
  final bool memberUsesOnly;
  final bool allowBareMounted;
  final int Function(AstNode) lineOf;
  final List<AwaitViolation> violations = [];

  int? analyzeBlock(Block block, {required int? initialAwaitLine}) {
    var awaitLine = initialAwaitLine;
    for (final stmt in block.statements) {
      awaitLine = _analyzeStatement(stmt, awaitLine);
      if (_alwaysTerminates(stmt)) return null;
    }
    return awaitLine;
  }

  int? _analyzeStatement(Statement stmt, int? awaitLine) {
    if (stmt is Block) {
      return analyzeBlock(stmt, initialAwaitLine: awaitLine);
    }

    if (stmt is IfStatement) {
      final cond = stmt.expression;
      // Check condition itself for context uses and awaits.
      final condResult = _analyzeExpression(cond, awaitLine);
      final condAwait = condResult;

      final isPositiveMounted = _isPositiveMountedCheck(cond);
      final isNegativeMounted = _isNegativeMountedCheck(cond);

      final thenInitial = isPositiveMounted ? null : condAwait;
      final elseInitial = isNegativeMounted ? null : condAwait;

      final thenOut = _analyzeStatement(stmt.thenStatement, thenInitial);
      final thenTerminates = _alwaysTerminates(stmt.thenStatement);

      int? elseOut = elseInitial;
      var elseTerminates = false;
      if (stmt.elseStatement != null) {
        elseOut = _analyzeStatement(stmt.elseStatement!, elseInitial);
        elseTerminates = _alwaysTerminates(stmt.elseStatement!);
      }

      // `if (!mounted) return;` guards everything after the `if`.
      if (isNegativeMounted && thenTerminates && stmt.elseStatement == null) {
        return null;
      }
      if (thenTerminates && !elseTerminates) return elseOut;
      if (elseTerminates && !thenTerminates) return thenOut;
      if (thenTerminates && elseTerminates) return null;
      return thenOut ?? elseOut;
    }

    if (stmt is TryStatement) {
      final bodyOut = analyzeBlock(stmt.body, initialAwaitLine: awaitLine);
      int? catchOut;
      for (final clause in stmt.catchClauses) {
        final out = analyzeBlock(
          clause.body,
          initialAwaitLine: bodyOut ?? awaitLine,
        );
        catchOut ??= out;
      }
      var afterTry = bodyOut ?? catchOut;
      if (stmt.finallyBlock != null) {
        afterTry = analyzeBlock(stmt.finallyBlock!, initialAwaitLine: afterTry);
      }
      return afterTry;
    }

    if (stmt is ForStatement) {
      final bodyOut = _analyzeStatement(stmt.body, awaitLine);
      return bodyOut ?? awaitLine;
    }

    if (stmt is WhileStatement) {
      final condOut = _analyzeExpression(stmt.condition, awaitLine);
      final bodyOut = _analyzeStatement(stmt.body, condOut);
      return bodyOut ?? condOut;
    }

    if (stmt is SwitchStatement) {
      var cur = _analyzeExpression(stmt.expression, awaitLine);
      int? merged = cur;
      for (final member in stmt.members) {
        var branchAwait = cur;
        for (final s in member.statements) {
          branchAwait = _analyzeStatement(s, branchAwait);
          if (_alwaysTerminates(s)) {
            branchAwait = null;
            break;
          }
        }
        merged ??= branchAwait;
      }
      return merged;
    }

    if (stmt is ExpressionStatement) {
      return _analyzeExpression(stmt.expression, awaitLine);
    }

    if (stmt is ReturnStatement) {
      if (stmt.expression != null) {
        _analyzeExpression(stmt.expression!, awaitLine);
      }
      return null;
    }

    if (stmt is VariableDeclarationStatement) {
      var cur = awaitLine;
      for (final v in stmt.variables.variables) {
        if (v.initializer != null) {
          cur = _analyzeExpression(v.initializer!, cur);
        }
      }
      return cur;
    }

    return awaitLine;
  }

  int? _analyzeExpression(Expression expr, int? awaitLine) {
    final scanner = ExprAwaitAndContextScanner(
      contextNames: contextNames,
      guardNames: guardNames,
      memberUsesOnly: memberUsesOnly,
      allowBareMounted: allowBareMounted,
      initialAwaitLine: awaitLine,
      lineOf: lineOf,
      violations: violations,
    );
    expr.accept(scanner);
    return scanner.awaitLine;
  }

  bool _isPositiveMountedCheck(Expression expr) {
    if (expr is ParenthesizedExpression) {
      return _isPositiveMountedCheck(expr.expression);
    }
    if (_isMountedExpr(expr)) return true;
    if (expr is PrefixExpression &&
        expr.operator.type == TokenType.BANG &&
        _isClosedExpr(expr.operand)) {
      return true;
    }
    if (expr is BinaryExpression &&
        expr.operator.type == TokenType.AMPERSAND_AMPERSAND) {
      return _isPositiveMountedCheck(expr.leftOperand) ||
          _isPositiveMountedCheck(expr.rightOperand);
    }
    return false;
  }

  bool _isNegativeMountedCheck(Expression expr) {
    if (expr is ParenthesizedExpression) {
      return _isNegativeMountedCheck(expr.expression);
    }
    if (_isClosedExpr(expr)) return true;
    if (expr is PrefixExpression && expr.operator.type == TokenType.BANG) {
      return _isMountedExpr(expr.operand);
    }
    if (expr is BinaryExpression && expr.operator.type == TokenType.BAR_BAR) {
      return _isNegativeMountedCheck(expr.leftOperand) ||
          _isNegativeMountedCheck(expr.rightOperand);
    }
    return false;
  }

  /// `isClosed` is how a Bloc or controller says it is already disposed.
  bool _isClosedExpr(Expression expr) =>
      expr is SimpleIdentifier && expr.name == 'isClosed';

  bool _isMountedExpr(Expression expr) {
    if (expr is ParenthesizedExpression) return _isMountedExpr(expr.expression);
    if (expr is SimpleIdentifier &&
        expr.name == 'mounted' &&
        allowBareMounted) {
      return true;
    }
    if (expr is PrefixedIdentifier &&
        expr.identifier.name == 'mounted' &&
        guardNames.contains(expr.prefix.name)) {
      return true;
    }
    if (expr is PropertyAccess &&
        expr.propertyName.name == 'mounted' &&
        expr.target is SimpleIdentifier &&
        guardNames.contains((expr.target as SimpleIdentifier).name)) {
      return true;
    }
    return false;
  }

  bool _alwaysTerminates(Statement stmt) {
    if (stmt is ReturnStatement ||
        stmt is BreakStatement ||
        stmt is ContinueStatement) {
      return true;
    }
    if (stmt is ExpressionStatement && stmt.expression is ThrowExpression) {
      return true;
    }
    if (stmt is Block && stmt.statements.isNotEmpty) {
      return _alwaysTerminates(stmt.statements.last);
    }
    if (stmt is IfStatement && stmt.elseStatement != null) {
      return _alwaysTerminates(stmt.thenStatement) &&
          _alwaysTerminates(stmt.elseStatement!);
    }
    return false;
  }
}

class ExprAwaitAndContextScanner extends RecursiveAstVisitor<void> {
  ExprAwaitAndContextScanner({
    required this.contextNames,
    required this.allowBareMounted,
    required int? initialAwaitLine,
    required this.lineOf,
    required this.violations,
    Set<String>? guardNames,
    this.memberUsesOnly = false,
  }) : awaitLine = initialAwaitLine,
       guardNames = guardNames ?? contextNames;

  final Set<String> contextNames;
  final Set<String> guardNames;
  final bool memberUsesOnly;
  final bool allowBareMounted;
  int? awaitLine;
  final int Function(AstNode) lineOf;
  final List<AwaitViolation> violations;

  @override
  void visitFunctionExpression(FunctionExpression node) {
    // Do not walk into nested closures with the outer await state; nested
    // closures run independently when invoked later.
  }

  @override
  void visitAwaitExpression(AwaitExpression node) {
    // Evaluate operand BEFORE updating `awaitLine`, so `await showDialog(context: context)`
    // before any prior await is NOT flagged as after-await.
    node.expression.accept(this);
    awaitLine = lineOf(node);
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    node.condition.accept(this);
    if (_isMountedCheck(node.condition)) {
      // `mounted ? use(context) : fallback` — then branch is guarded.
      node.elseExpression.accept(this);
      return;
    }
    if (_isNegatedMountedCheck(node.condition)) {
      node.thenExpression.accept(this);
      return;
    }
    node.thenExpression.accept(this);
    node.elseExpression.accept(this);
  }

  @override
  void visitBinaryExpression(BinaryExpression node) {
    node.leftOperand.accept(this);
    if (node.operator.type == TokenType.AMPERSAND_AMPERSAND &&
        _isMountedCheck(node.leftOperand)) {
      // `mounted && use(context)` — RHS is guarded.
      return;
    }
    if (node.operator.type == TokenType.BAR_BAR &&
        _isNegatedMountedCheck(node.leftOperand)) {
      return;
    }
    node.rightOperand.accept(this);
  }

  @override
  void visitPrefixedIdentifier(PrefixedIdentifier node) {
    // `context.mounted` is a safe guard check, not an unsafe use.
    if (node.identifier.name == 'mounted' &&
        guardNames.contains(node.prefix.name)) {
      return;
    }
    super.visitPrefixedIdentifier(node);
  }

  @override
  void visitPropertyAccess(PropertyAccess node) {
    if (node.propertyName.name == 'mounted' &&
        node.target is SimpleIdentifier &&
        guardNames.contains((node.target as SimpleIdentifier).name)) {
      return;
    }
    super.visitPropertyAccess(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (awaitLine == null) return;
    if (!contextNames.contains(node.name)) return;
    // Skip named argument labels like `context: somethingElse` (where `node` is
    // the Label, not the argument value) and property names like `foo.context`.
    final parent = node.parent;
    if (parent is Label) return;
    if (parent is PrefixedIdentifier && identical(parent.identifier, node)) {
      return;
    }
    if (parent is PropertyAccess && identical(parent.propertyName, node)) {
      return;
    }
    if (parent is NamedArgument && identical(parent.name, node)) {
      return;
    }
    if (memberUsesOnly && !_isMemberTarget(node)) return;
    violations.add(AwaitViolation(awaitLine!, lineOf(node)));
  }

  bool _isMemberTarget(SimpleIdentifier node) {
    final parent = node.parent;
    return parent is PrefixedIdentifier ||
        parent is PropertyAccess ||
        parent is MethodInvocation && identical(parent.target, node);
  }

  bool _isMountedCheck(Expression expr) {
    if (expr is ParenthesizedExpression) {
      return _isMountedCheck(expr.expression);
    }
    if (expr is SimpleIdentifier &&
        expr.name == 'mounted' &&
        allowBareMounted) {
      return true;
    }
    if (expr is PrefixedIdentifier &&
        expr.identifier.name == 'mounted' &&
        guardNames.contains(expr.prefix.name)) {
      return true;
    }
    return false;
  }

  bool _isNegatedMountedCheck(Expression expr) {
    if (expr is ParenthesizedExpression) {
      return _isNegatedMountedCheck(expr.expression);
    }
    return expr is PrefixExpression &&
        expr.operator.type == TokenType.BANG &&
        _isMountedCheck(expr.operand);
  }
}
