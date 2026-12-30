import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

import '../atlas.dart';
import 'context.dart';
import 'health.dart';
import 'ui_await_analysis.dart';
import 'ui_context_await_rule.dart';

/// Reports Riverpod `ref` used after an `await` in an object that may have been
/// disposed meanwhile: a `ConsumerState` or an auto-dispose notifier.
class RiverpodRefAfterDisposeRule extends Rule {
  const RiverpodRefAfterDisposeRule();

  @override
  String get id => 'riverpod-ref-after-dispose';

  @override
  String get summary =>
      'Riverpod ref is used after an await without checking that its owner is still mounted.';

  @override
  Iterable<Finding> run(RuleContext context) sync* {
    final owners = <_Owner>[];
    for (final file in context.ir) {
      final path = asString(file['f']) ?? '';
      final parsed = context.parseFile(path);
      if (parsed == null) continue;
      for (final node in parsed.unit.declarations) {
        if (node is! ClassDeclaration) continue;
        final isState =
            node.extendsClause?.superclass.name.lexeme == 'ConsumerState';
        if (isState || _isAutoDisposeNotifier(context, node)) {
          owners.add(_Owner(path, parsed.lineInfo, node, isState));
        }
      }
    }
    if (owners.isEmpty) return;

    // Lines `context-after-await` already reports are not reported twice.
    final reported = {
      for (final finding in const ContextAfterAwaitRule().run(context))
        for (final e in finding.evidence) '${e.file}:${e.line}',
    };
    for (final owner in owners) {
      yield* _findings(owner, reported);
    }
  }

  Iterable<Finding> _findings(_Owner owner, Set<String> reported) sync* {
    final body = owner.node.body;
    if (body is! BlockClassBody) return;
    final className = owner.node.namePart.typeName.lexeme;
    final methods = body.members.whereType<MethodDeclaration>().toList();
    // While a provider builds, its listeners keep it alive, and so do the
    // helpers that `build` calls.
    final building = owner.isState ? const <String>{} : _calledByBuild(methods);
    final flags = _disposalFlags(owner.node);
    for (final member in methods) {
      if (building.contains(member.name.lexeme)) continue;
      // The class keeps its own record of being disposed and checks it.
      if (_checksAny(member, flags)) continue;
      final uses = [
        for (final violation in _violations(owner, member))
          if (!reported.contains('${owner.path}:${violation.useLine}'))
            violation,
      ];
      if (uses.isEmpty) continue;
      final label = '$className.${member.name.lexeme}';
      final guard = owner.isState ? 'mounted' : 'ref.mounted';
      yield Finding(
        rule: id,
        severity: owner.isState ? Severity.risk : Severity.note,
        title: '$label uses ref after an await',
        detail: owner.isState
            ? '$label reads ref after an asynchronous gap without checking '
                  'mounted. Riverpod throws if the widget was disposed meanwhile.'
            : '$label reads ref after an asynchronous gap. $className is '
                  'auto-disposed, so ref throws if nothing listens to it any more.',
        evidence: dedupeEvidence([
          for (final use in uses) ...[
            Evidence(owner.path, use.awaitLine),
            Evidence(owner.path, use.useLine),
          ],
        ]),
        fix: 'Check if (!$guard) return; after awaiting, before using ref.',
      );
    }
  }

  List<AwaitViolation> _violations(_Owner owner, MethodDeclaration member) {
    final bodies = _AsyncBodies();
    member.accept(bodies);
    return [
      for (final body in bodies.found)
        (AsyncBlockAnalyzer(
          contextNames: const {'ref'},
          guardNames: const {'ref', 'context'},
          memberUsesOnly: true,
          allowBareMounted: true,
          lineOf: (node) => owner.lines.getLocation(node.offset).lineNumber,
        )..analyzeBlock(body.block, initialAwaitLine: null)).violations,
    ].expand((v) => v).toList();
  }

  /// `build` and every method of the class it reaches.
  Set<String> _calledByBuild(List<MethodDeclaration> methods) {
    final byName = {for (final m in methods) m.name.lexeme: m};
    final reached = <String>{};
    final queue = ['build'];
    while (queue.isNotEmpty) {
      final method = byName[queue.removeLast()];
      if (method == null || !reached.add(method.name.lexeme)) continue;
      final source = method.body.toSource();
      queue.addAll(
        byName.keys.where(
          (name) =>
              RegExp('(?<![\\w.])${RegExp.escape(name)}\\(').hasMatch(source),
        ),
      );
    }
    return reached;
  }

  /// Fields assigned when the object is disposed, in `dispose()` or
  /// `ref.onDispose`.
  Set<String> _disposalFlags(ClassDeclaration node) {
    final finder = _DisposalAssignments();
    node.accept(finder);
    return finder.fields;
  }

  bool _checksAny(MethodDeclaration member, Set<String> fields) {
    if (fields.isEmpty) return false;
    final conditions = _Conditions();
    member.accept(conditions);
    return fields.any(
      (f) => conditions.found.any(
        (c) => RegExp('\\b${RegExp.escape(f)}\\b').hasMatch(c),
      ),
    );
  }

  bool _isAutoDisposeNotifier(RuleContext context, ClassDeclaration node) {
    final superclass = node.extendsClause?.superclass.name.lexeme ?? '';
    final name = node.namePart.typeName.lexeme;
    // `keepAlive()` may hold the provider for as long as it needs.
    if (node.body.toSource().contains('ref.keepAlive(')) return false;
    if (superclass.startsWith('AutoDispose') &&
        superclass.endsWith('Notifier')) {
      return true;
    }
    if (superclass == '_\$$name') {
      return node.metadata.any((annotation) {
        final source = annotation.toSource();
        return source == '@riverpod' ||
            source.startsWith('@Riverpod(') &&
                !source.contains('keepAlive: true');
      });
    }
    if (!superclass.endsWith('Notifier')) return false;
    final provider = RegExp(
      'NotifierProvider\\s*\\.\\s*autoDispose[\\w.\\s]*'
      '(<\\s*$name\\b|\\(\\s*$name\\.new\\b)',
    );
    return context.ir.any(
      (file) =>
          provider.hasMatch(context.readFile(asString(file['f']) ?? '') ?? ''),
    );
  }
}

class _Owner {
  const _Owner(this.path, this.lines, this.node, this.isState);

  final String path;
  final LineInfo lines;
  final ClassDeclaration node;
  final bool isState;
}

/// Names assigned inside `dispose()` or an `onDispose` callback.
class _DisposalAssignments extends RecursiveAstVisitor<void> {
  final Set<String> fields = {};
  bool _disposing = false;

  void _within(void Function() visit) {
    final before = _disposing;
    _disposing = true;
    visit();
    _disposing = before;
  }

  @override
  void visitMethodDeclaration(MethodDeclaration node) {
    if (node.name.lexeme == 'dispose') {
      _within(() => super.visitMethodDeclaration(node));
    } else {
      super.visitMethodDeclaration(node);
    }
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (node.methodName.name == 'onDispose') {
      _within(() => super.visitMethodInvocation(node));
    } else {
      super.visitMethodInvocation(node);
    }
  }

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    final target = node.leftHandSide;
    if (_disposing && target is SimpleIdentifier) fields.add(target.name);
    super.visitAssignmentExpression(node);
  }
}

/// The source of every `if` and `?:` condition.
class _Conditions extends RecursiveAstVisitor<void> {
  final List<String> found = [];

  @override
  void visitIfStatement(IfStatement node) {
    found.add(node.expression.toSource());
    super.visitIfStatement(node);
  }

  @override
  void visitConditionalExpression(ConditionalExpression node) {
    found.add(node.condition.toSource());
    super.visitConditionalExpression(node);
  }
}

/// Async function bodies, except those where `ref` or `context` is a parameter
/// of an enclosing closure and so belongs to another widget.
class _AsyncBodies extends RecursiveAstVisitor<void> {
  final List<BlockFunctionBody> found = [];

  @override
  void visitFunctionExpression(FunctionExpression node) {
    final shadows =
        node.parameters?.parameters.any(
          (p) => const {'ref', 'context'}.contains(p.name?.lexeme),
        ) ??
        false;
    if (!shadows) super.visitFunctionExpression(node);
  }

  @override
  void visitBlockFunctionBody(BlockFunctionBody node) {
    if (node.isAsynchronous && !node.isGenerator) found.add(node);
    super.visitBlockFunctionBody(node);
  }
}
