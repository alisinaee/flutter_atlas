import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../atlas.dart';
import 'context.dart';
import 'health.dart';
import 'ui_await_analysis.dart';

/// Reports uses of `BuildContext` after an `await` without an intervening
/// `mounted` or `context.mounted` check.
class ContextAfterAwaitRule extends Rule {
  const ContextAfterAwaitRule();

  @override
  String get id => 'context-after-await';

  @override
  String get summary =>
      'BuildContext is used after an await without checking mounted or context.mounted first.';

  @override
  Iterable<Finding> run(RuleContext context) {
    final findings = <Finding>[];

    for (final file in context.ir) {
      final filePath = asString(file['f']) ?? '';
      if (filePath.isEmpty) continue;
      final parsed = context.parseFile(filePath);
      if (parsed == null) continue;

      final visitor = _ContextAfterAwaitFileVisitor(
        filePath: filePath,
        lineInfo: parsed.lineInfo,
      );
      parsed.unit.accept(visitor);
      findings.addAll(visitor.findings);
    }
    return findings;
  }
}

class _ContextAfterAwaitFileVisitor extends RecursiveAstVisitor<void> {
  _ContextAfterAwaitFileVisitor({
    required this.filePath,
    required this.lineInfo,
  });

  final String filePath;
  final dynamic lineInfo;
  final List<Finding> findings = [];

  int _line(AstNode node) =>
      lineInfo.getLocation(node.offset).lineNumber as int;

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    final ext = node.extendsClause?.superclass.toSource() ?? '';
    final isState = RegExp(r'^(?:Consumer)?State<').hasMatch(ext);
    final className = node.namePart.typeName.lexeme;

    final members = node.body is BlockClassBody
        ? (node.body as BlockClassBody).members
        : const <ClassMember>[];

    for (final member in members) {
      if (member is MethodDeclaration) {
        final contextNames = <String>{
          if (isState) 'context',
          ..._buildContextParamNames(member.parameters),
        };
        if (contextNames.isEmpty) continue;
        _analyzeFunctionBody(
          body: member.body,
          contextNames: contextNames,
          ownerLabel: '$className.${member.name.lexeme}',
          allowBareMounted: isState,
        );
      }
    }
  }

  @override
  void visitFunctionDeclaration(FunctionDeclaration node) {
    if (node.parent is CompilationUnit) {
      final contextNames = _buildContextParamNames(
        node.functionExpression.parameters,
      );
      if (contextNames.isNotEmpty) {
        _analyzeFunctionBody(
          body: node.functionExpression.body,
          contextNames: contextNames,
          ownerLabel: node.name.lexeme,
          allowBareMounted: false,
        );
      }
    }
  }

  void _analyzeFunctionBody({
    required FunctionBody body,
    required Set<String> contextNames,
    required String ownerLabel,
    required bool allowBareMounted,
  }) {
    if (body is BlockFunctionBody && body.isAsynchronous && !body.isGenerator) {
      final analyzer = AsyncBlockAnalyzer(
        contextNames: contextNames,
        allowBareMounted: allowBareMounted,
        lineOf: _line,
      );
      analyzer.analyzeBlock(body.block, initialAwaitLine: null);
      if (analyzer.violations.isNotEmpty) {
        final evidence = dedupeEvidence([
          for (final v in analyzer.violations) ...[
            Evidence(filePath, v.awaitLine),
            Evidence(filePath, v.useLine),
          ],
        ]);
        findings.add(
          Finding(
            rule: 'context-after-await',
            severity: Severity.risk,
            title: '$ownerLabel uses BuildContext after an await',
            detail:
                'BuildContext is accessed after an asynchronous gap without '
                'checking mounted or context.mounted, which can throw if the widget was disposed.',
            evidence: evidence,
            fix:
                'Check if (!mounted) return; (or if (!context.mounted) return;) after awaiting before using BuildContext.',
          ),
        );
      }
    }

    // Also inspect nested async closures (e.g. `onPressed: () async { ... }`)
    // that capture an outer `BuildContext`.
    final nestedFinder = _NestedAsyncClosureFinder(
      outerContextNames: contextNames,
      allowBareMounted: allowBareMounted,
      onClosure: (fnBody, activeNames, nestedAllowMounted, closureLine) {
        _analyzeFunctionBody(
          body: fnBody,
          contextNames: activeNames,
          ownerLabel: '$ownerLabel (callback at line $closureLine)',
          allowBareMounted: nestedAllowMounted,
        );
      },
      lineOf: _line,
    );
    body.accept(nestedFinder);
  }

  static Set<String> _buildContextParamNames(FormalParameterList? params) {
    if (params == null) return const {};
    final names = <String>{};
    for (final param in params.parameters) {
      if (param is RegularFormalParameter &&
          baseTypeName(param.type?.toSource()) == 'BuildContext' &&
          param.name != null) {
        names.add(param.name!.lexeme);
      }
    }
    return names;
  }
}

class _NestedAsyncClosureFinder extends RecursiveAstVisitor<void> {
  _NestedAsyncClosureFinder({
    required this.outerContextNames,
    required this.allowBareMounted,
    required this.onClosure,
    required this.lineOf,
  });

  final Set<String> outerContextNames;
  final bool allowBareMounted;
  final void Function(
    BlockFunctionBody body,
    Set<String> activeNames,
    bool allowBareMounted,
    int line,
  )
  onClosure;
  final int Function(AstNode) lineOf;

  @override
  void visitFunctionExpression(FunctionExpression node) {
    final paramNames = <String>{};
    final newContextParams = <String>{};
    final params = node.parameters;
    if (params != null) {
      for (final p in params.parameters) {
        final name = p.name?.lexeme;
        if (name != null) {
          paramNames.add(name);
          if (p is RegularFormalParameter &&
              baseTypeName(p.type?.toSource()) == 'BuildContext') {
            newContextParams.add(name);
          }
        }
      }
    }

    // Remove shadowed non-BuildContext parameters; add new BuildContext parameters.
    final active = {
      ...outerContextNames.difference(paramNames),
      ...newContextParams,
    };

    final body = node.body;
    if (body is BlockFunctionBody &&
        body.isAsynchronous &&
        !body.isGenerator &&
        active.isNotEmpty) {
      onClosure(body, active, allowBareMounted, lineOf(node));
      // Do not recurse into this closure's body; `onClosure` will handle its own
      // nested closures cleanly with the updated `active` set.
      return;
    }

    // Continue walking non-async closures (e.g. `builder: (ctx) { return ...; }`)
    // with the updated `active` set.
    if (active.isNotEmpty) {
      final child = _NestedAsyncClosureFinder(
        outerContextNames: active,
        allowBareMounted: allowBareMounted,
        onClosure: onClosure,
        lineOf: lineOf,
      );
      body.accept(child);
    }
  }
}
