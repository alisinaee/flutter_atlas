/// The project's own dialog, sheet and message helpers, told apart by what
/// their body calls, so each dialog is counted once.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../types/analysis.dart';

/// A place in a file, as `(path, line)`.
typedef Place = (String, int);

/// A call of a helper that shows whatever its caller hands it.
typedef HelperUse = ({String kind, String name, Expression at});

/// A call of a helper whose one overlay entry stands for all of them.
typedef HelperCall = ({AstNode at, String file, int line, String? text});

/// What the helpers change in the list of overlays.
class DialogHelpers {
  /// The callers of a helper, by the place of the overlay call inside it.
  final Map<Place, List<HelperCall>> by = {};

  /// Where a message helper shows its message, with the helper's name, so the
  /// entry exists even when nothing else lists that line.
  final Map<Place, ({String name, AstNode at})> messages = {};

  /// Overlay calls not to list: a helper's own call when its callers are
  /// listed, and the calls of a helper with fixed content.
  final Set<Place> hidden = {};

  /// Calls to list: one dialog per caller of a generic helper.
  final List<HelperUse> uses = [];
}

/// Parameters through which a caller chooses what is shown.
final RegExp _content = RegExp(r'\bWidget(Builder)?\b');

/// How deep a helper may call another helper.
const int _maxDepth = 2;

/// Reads every helper. [kindOf] names the kind of a package overlay call from
/// its name and target, or `null` when it is none.
DialogHelpers findDialogHelpers(
  Analysis analysis,
  String? Function(String name, String target) kindOf,
) {
  final project = analysis.project;
  final result = DialogHelpers();
  Place place(AstNode node) =>
      (project.unitOf(node).path, project.lineOf(node));

  // Helper declaration to its kind and the overlay call inside it.
  final helpers = <AstNode, ({String kind, AstNode inner, bool generic})>{};
  final functions = <FunctionInfo>{};
  for (final call in analysis.calls.calls) {
    functions.addAll(analysis.calls.targets(call));
  }
  // Helpers whose message is worded by the caller.
  final messages = <AstNode, ({AstNode inner, FunctionInfo function})>{};
  for (var depth = 0; depth < _maxDepth; depth++) {
    for (final function in functions) {
      final body = function.body;
      if (body == null || helpers.containsKey(function.node)) continue;
      final collector = _Invocations();
      body.accept(collector);
      for (final node in collector.found) {
        final call = analysis.calls.callAt(node);
        if (call == null) continue;
        final targets = analysis.calls.targets(call);
        final nested = [for (final t in targets) ?helpers[t.node]];
        final kind = targets.isEmpty
            ? kindOf(call.name, call.target?.toSource() ?? '')
            : nested.firstOrNull?.kind;
        final forwarded = [
          for (final t in targets) ?messages[t.node],
        ].firstOrNull;
        if ((kind == 'message' || forwarded != null) &&
            _isBrief(function) &&
            _textParameter(function, node) != null) {
          messages[function.node] = (
            inner: forwarded?.inner ?? node,
            function: function,
          );
        }
        // Whether a helper's message is one or many is a matter of taste:
        // messages are listed where they are written.
        if (kind == null || kind == 'message') continue;
        helpers[function.node] = (
          kind: kind,
          inner: node,
          generic: _isShared(function) && _handsOn(function, node),
        );
        break;
      }
    }
  }

  final callers = <AstNode, List<Call>>{};
  for (final call in analysis.calls.calls) {
    for (final target in analysis.calls.targets(call)) {
      // A recursive call is not another dialog.
      if (helpers.containsKey(target.node) &&
          project.enclosingFunction(call.node)?.node != target.node) {
        (callers[target.node] ??= []).add(call);
      }
    }
  }
  HelperCall seen(Call call, FunctionInfo function, AstNode shown) {
    final (file, line) = place(call.node);
    return (
      at: call.node,
      file: file,
      line: line,
      text: _textGiven(function, shown, call),
    );
  }

  for (final MapEntry(key: node, value: message) in messages.entries) {
    result.messages[place(message.inner)] = (
      name: message.function.name,
      at: message.inner,
    );
    for (final call in analysis.calls.callersOf(node)) {
      final caller = project.enclosingFunction(call.node)?.node;
      // A helper passing the text on is listed through its own callers.
      if (caller == node) continue;
      // The message is one entry, where it is written: a call of the helper,
      // whatever its name, is not another one.
      result.hidden.add(place(call.node));
      // A helper passing its own text on is listed through its callers.
      final outer = messages[caller];
      if (outer != null && _textParameter(outer.function, call.node) != null) {
        continue;
      }
      (result.by[place(message.inner)] ??= []).add(
        seen(call, message.function, message.function.body!),
      );
    }
  }
  for (final MapEntry(key: node, value: calls) in callers.entries) {
    final helper = helpers[node]!;
    for (final call in calls) {
      result.hidden.add(place(call.node));
    }
    // With one caller there is one dialog, and it is written in the helper.
    if (!helper.generic || calls.length < 2) {
      (result.by[place(helper.inner)] ??= []).addAll([
        for (final call in calls)
          seen(call, project.functionAt(node)!, helper.inner),
      ]);
      continue;
    }
    result.hidden.add(place(helper.inner));
    for (final call in calls) {
      final caller = project.enclosingFunction(call.node);
      // A helper forwarding to a helper is itself listed at its callers.
      if (caller != null && (helpers[caller.node]?.generic ?? false)) continue;
      result.uses.add((kind: helper.kind, name: call.name, at: call.node));
    }
  }
  return result;
}

/// Whether [function] does little besides showing something.
bool _isBrief(FunctionInfo function) {
  final body = function.body;
  return body is! BlockFunctionBody || body.block.statements.length <= 4;
}

/// The parameter of [function] that words what [shown] says: a `String` one
/// if there is one, never the context.
FormalParameter? _textParameter(FunctionInfo function, AstNode shown) {
  final names = _Names();
  shown.accept(names);
  final used = [
    for (final p in function.parameters?.parameters ?? <FormalParameter>[])
      if (p.name case final name?
          when !p.toSource().contains('BuildContext') &&
              name.lexeme != 'context' &&
              names.found.contains(name.lexeme))
        p,
  ];
  return used.where((p) => p.toSource().contains('String')).firstOrNull ??
      used.firstOrNull;
}

/// What [call] passes as that text: a string's content, otherwise the source.
String? _textGiven(FunctionInfo function, AstNode shown, Call call) {
  final parameter = _textParameter(function, shown);
  if (parameter == null) return null;
  final value = const Env()
      .bind(function.node, call)
      .argument(parameter, function.node);
  final text = value.argument;
  if (text == null) return null;
  if (text is SimpleStringLiteral) return text.value;
  final source = text.toSource();
  return source.length > 80 ? source.substring(0, 80) : source;
}

/// Whether [function] is meant for several screens.
bool _isShared(FunctionInfo function) {
  final owner = function.owner;
  return owner == null ||
      function.isStatic ||
      function.extensionOn != null ||
      owner.node is MixinDeclaration;
}

/// Whether a widget or builder that the caller passes is what [shown] shows.
bool _handsOn(FunctionInfo function, AstNode shown) {
  final source = shown.toSource();
  return (function.parameters?.parameters ?? <FormalParameter>[]).any((p) {
    final name = p.name?.lexeme;
    return name != null &&
        _content.hasMatch(p.toSource()) &&
        RegExp('\\b$name\\b').hasMatch(source);
  });
}

/// The plain names read, not the members or labels that happen to share them.
class _Names extends RecursiveAstVisitor<void> {
  final Set<String> found = {};

  @override
  void visitSimpleIdentifier(SimpleIdentifier node) {
    final parent = node.parent;
    if (parent is PrefixedIdentifier && parent.identifier == node ||
        parent is PropertyAccess && parent.propertyName == node ||
        parent is MethodInvocation && parent.methodName == node) {
      return;
    }
    found.add(node.name);
  }
}

class _Invocations extends RecursiveAstVisitor<void> {
  final List<Expression> found = [];

  @override
  void visitMethodInvocation(MethodInvocation node) {
    found.add(node);
    super.visitMethodInvocation(node);
  }
}
