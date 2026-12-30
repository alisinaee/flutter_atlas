import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

import '../atlas.dart';
import 'context.dart';
import 'health.dart';
import 'library_files.dart';
import 'ui_controller_rules.dart';

/// Reports `StreamSubscription` fields of an object with a lifecycle that are
/// filled by `.listen(` and never cancelled.
class StreamSubscriptionNotCancelledRule extends Rule {
  const StreamSubscriptionNotCancelledRule();

  @override
  String get id => 'stream-subscription-not-cancelled';

  @override
  String get summary =>
      'A stream subscription kept by a State, notifier, Bloc or controller is never cancelled.';

  @override
  Iterable<Finding> run(RuleContext context) sync* {
    for (final file in context.ir) {
      final path = asString(file['f']) ?? '';
      final parsed = context.parseFile(path);
      if (parsed == null) continue;
      for (final node in parsed.unit.declarations) {
        if (node is! ClassDeclaration || !_hasLifecycle(node)) continue;
        final leaks = _leaks(context, path, parsed.lineInfo, node);
        if (leaks.isNotEmpty) yield _finding(path, node, leaks);
      }
    }
  }

  Finding _finding(String path, ClassDeclaration node, List<_Leak> leaks) {
    final name = node.namePart.typeName.lexeme;
    final fields = leaks.map((l) => l.name).join(', ');
    final single = leaks.length == 1;
    return Finding(
      rule: id,
      severity: Severity.risk,
      title: '$name never cancels $fields',
      detail:
          '$name keeps the ${single ? 'subscription' : 'subscriptions'} $fields '
          'from listen() and never calls cancel(), so the '
          '${single ? 'listener keeps' : 'listeners keep'} running after $name '
          'is closed or disposed.',
      evidence: dedupeEvidence([
        for (final leak in leaks) ...[
          Evidence(path, leak.declaredAt),
          Evidence(path, leak.listenedAt),
        ],
      ]),
      fix: 'Call cancel() on $fields when $name is disposed or closed.',
    );
  }

  static const Set<String> _lifecycleTypes = {
    'State',
    'ConsumerState',
    'ChangeNotifier',
    'ValueNotifier',
    'Bloc',
    'Cubit',
    'HydratedBloc',
    'HydratedCubit',
    'GetxController',
  };

  bool _hasLifecycle(ClassDeclaration node) {
    final superclass = node.extendsClause?.superclass.name.lexeme;
    if (_lifecycleTypes.contains(superclass)) return true;
    final body = node.body;
    return body is BlockClassBody &&
        body.members.whereType<MethodDeclaration>().any(
          (m) => const {'dispose', 'close'}.contains(m.name.lexeme),
        );
  }

  List<_Leak> _leaks(
    RuleContext context,
    String path,
    LineInfo lines,
    ClassDeclaration node,
  ) {
    final body = node.body;
    if (body is! BlockClassBody) return const [];
    int lineOf(int offset) => lines.getLocation(offset).lineNumber;
    final leaks = <_Leak>[];
    for (final member in body.members) {
      if (member is! FieldDeclaration || member.isStatic) continue;
      final type = member.fields.type;
      if (type is! NamedType || type.name.lexeme != 'StreamSubscription') {
        continue;
      }
      for (final variable in member.fields.variables) {
        final name = variable.name.lexeme;
        final usage = _SubscriptionUsage(name);
        node.accept(usage);
        final listen =
            _listenCall(variable.initializer) ?? usage.listenCalls.firstOrNull;
        if (listen == null ||
            usage.handledElsewhere ||
            _endsByItself(listen, body) ||
            _cancelledOutside(context, path, name) ||
            namedByProjectMixin(context, path, node, name)) {
          continue;
        }
        leaks.add(
          _Leak(
            name,
            lineOf(variable.offset),
            lineOf(listen.methodName.offset),
          ),
        );
      }
    }
    return leaks;
  }

  /// Streams that finish on their own, or whose controller the class closes.
  bool _endsByItself(MethodInvocation listen, BlockClassBody body) {
    final source = listen.realTarget?.toSource() ?? '';
    if (RegExp(
      r'\.take\(|\.takeWhile\(|\.first|asStream\(|Stream(<[^>]*>)?\.(fromFuture|value|fromIterable)',
    ).hasMatch(source)) {
      return true;
    }
    final root = RegExp(r'^(?:this\.)?(\w+)').firstMatch(source)?.group(1);
    if (root == null) return false;
    return RegExp(
      '\\b${RegExp.escape(root)}\\s*[!?]?\\.\\.?(close|dispose)\\(',
    ).hasMatch(body.toSource());
  }

  /// A private field can only be cancelled from its own library; a public one
  /// that any other code names may be cancelled there.
  bool _cancelledOutside(RuleContext context, String path, String name) {
    final escaped = RegExp.escape(name);
    final cancel = RegExp('\\b$escaped\\s*[!?]?\\s*\\.\\.?\\s*cancel\\b');
    final library = context.libraryOf(path);
    if (library.any((f) => cancel.hasMatch(context.readFile(f) ?? ''))) {
      return true;
    }
    if (name.startsWith('_')) return false;
    final access = RegExp('\\.$escaped\\b');
    return context.ir.any((file) {
      final other = asString(file['f']) ?? '';
      return other != path && access.hasMatch(context.readFile(other) ?? '');
    });
  }
}

class _Leak {
  const _Leak(this.name, this.declaredAt, this.listenedAt);

  final String name;
  final int declaredAt;
  final int listenedAt;
}

/// The `listen(` call that produces [value], if it is one.
MethodInvocation? _listenCall(Expression? value) {
  if (value is CascadeExpression) return _listenCall(value.target);
  return value is MethodInvocation && value.methodName.name == 'listen'
      ? value
      : null;
}

/// How one class uses a subscription field.
class _SubscriptionUsage extends RecursiveAstVisitor<void> {
  _SubscriptionUsage(this.name);

  final String name;
  final List<MethodInvocation> listenCalls = [];

  /// Cancelled, or passed to something that may cancel it.
  bool handledElsewhere = false;

  /// Members that keep the subscription where it is.
  static const Set<String> _harmless = {
    'pause',
    'resume',
    'isPaused',
    'onData',
    'onError',
    'onDone',
  };

  @override
  void visitAssignmentExpression(AssignmentExpression node) {
    if (fieldNameOf(node.leftHandSide) == name) {
      final listen = _listenCall(node.rightHandSide);
      if (listen != null) listenCalls.add(listen);
    }
    super.visitAssignmentExpression(node);
  }

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    if (node.name != name) return;
    Expression use = node;
    final direct = node.parent;
    if (direct is PropertyAccess && identical(direct.propertyName, node)) {
      // `other.name` belongs to another object.
      if (direct.target is! ThisExpression) return;
      use = direct;
    }
    if (direct is PrefixedIdentifier && identical(direct.identifier, node)) {
      return;
    }
    if (use.parent is PostfixExpression) use = use.parent! as Expression;
    if (!_staysPut(use)) handledElsewhere = true;
  }

  bool _staysPut(Expression use) {
    final parent = use.parent;
    if (parent is AssignmentExpression) {
      return identical(parent.leftHandSide, use);
    }
    if (parent is BinaryExpression) {
      return const {'==', '!='}.contains(parent.operator.lexeme);
    }
    final member = switch (parent) {
      MethodInvocation(:final target) when identical(target, use) =>
        parent.methodName.name,
      PrefixedIdentifier(:final prefix) when identical(prefix, use) =>
        parent.identifier.name,
      PropertyAccess(:final target) when identical(target, use) =>
        parent.propertyName.name,
      _ => null,
    };
    return _harmless.contains(member);
  }
}
