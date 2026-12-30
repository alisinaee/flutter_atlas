/// Follows a project's own wrappers: when the path, key or screen of a call is
/// a parameter of the surrounding function, the fact belongs to the callers
/// that give a concrete value.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../types/analysis.dart';

/// One concrete use of a sink.
class Lifted<R> {
  const Lifted(this.value, this.site, this.env);

  /// The evaluated result.
  final R value;

  /// Where the value was given: the sink itself, or a call of its wrapper.
  final Expression site;
  final Env env;
}

const int _maxWrapperDepth = 6;
const int _maxCallers = 2000;

/// Evaluates [evaluate] at [sink] and, while the result is not [concrete] but
/// depends on parameters, at the callers of the function that owns them.
///
/// When no caller gives a concrete value, a function with several callers is
/// reported once per caller (they are distinct requests), otherwise at [sink].
/// With [preferCallers], the callers are reported even when there is only one.
/// A sink whose own value is [bare] says nothing by itself, so it is never
/// listed beside callers that do. A caller whose value is [silent] passed
/// nothing, so then the sink is all there is to show for it.
/// With [dropUncalled], a forwarding method inside a wrapper chain that
/// nothing calls is left out: it never runs.
/// Callers for which [opaque] is true belong to an adapted helper and are not
/// followed: the adapter reports that helper's calls instead.
/// With [improves], an already concrete value still moves to the callers when
/// one of them spells out more of it (a path segment passed as an argument).
List<Lifted<R>> follow<R>(
  Analysis analysis,
  Expression sink, {
  required R Function(Env env) evaluate,
  required bool Function(R value) concrete,
  required Set<AstNode> Function(R value) needs,
  bool preferCallers = false,
  bool Function(R caller, R own)? improves,
  bool runtimeAtSink = false,
  bool dropUncalled = false,
  bool Function(R value)? bare,
  bool Function(R value)? silent,
  bool Function(AstNode at)? opaque,
}) {
  (List<Lifted<R>>, bool) walk(Env env, Expression site, Set<AstNode> seen) {
    final value = evaluate(env);
    final here = ([Lifted(value, site, env)], concrete(value));
    if (here.$2 && improves == null || seen.length >= _maxWrapperDepth) {
      return here;
    }

    final wanted = needs(value);
    if (wanted.isEmpty) return here;
    final enclosing = analysis.project.enclosingFunction(site)?.node;
    final function = wanted.contains(enclosing)
        ? enclosing
        : wanted
              .where(
                (n) =>
                    n is ConstructorDeclaration ||
                    n is PrimaryConstructorDeclaration,
              )
              .firstOrNull;
    if (function == null || seen.contains(function)) return here;
    var callers = analysis.calls.callersOf(function).take(_maxCallers).toList();
    if (opaque != null && callers.isNotEmpty) {
      callers = [
        for (final call in callers)
          if (!opaque(call.node)) call,
      ];
      // Only an adapted helper calls it: that helper's callers have the fact.
      if (callers.isEmpty) return (<Lifted<R>>[], false);
    }
    if (callers.isEmpty) {
      final forwards =
          dropUncalled &&
          seen.isNotEmpty &&
          enclosing == function &&
          analysis.project.functionAt(function)?.body is ExpressionFunctionBody;
      return forwards ? (<Lifted<R>>[], false) : here;
    }

    final children = [
      for (final call in callers)
        walk(env.bind(function, call), call.node, {...seen, function}),
    ];
    if (here.$2) {
      final better = children.any(
        (c) => c.$1.any((use) => improves!(use.value, value)),
      );
      return better ? ([for (final c in children) ...c.$1], true) : here;
    }
    final resolved = children.any((c) => c.$2);
    final replaced =
        (bare?.call(value) ?? false) &&
        !children.any(
          (c) => c.$1.any((use) => silent?.call(use.value) ?? false),
        );
    if (runtimeAtSink &&
        resolved &&
        !children.every((c) => c.$2) &&
        !replaced) {
      // The callers that spell it out, and the helper itself for the rest.
      return (
        [
          for (final c in children)
            if (c.$2) ...c.$1,
          ...here.$1,
        ],
        true,
      );
    }
    if (resolved || preferCallers) {
      return ([for (final c in children) ...c.$1], resolved);
    }
    final isConstructor =
        function is ConstructorDeclaration ||
        function is PrimaryConstructorDeclaration;
    if (!runtimeAtSink &&
        seen.isEmpty &&
        callers.length > 1 &&
        !isConstructor) {
      return (
        [
          for (final call in callers)
            Lifted(
              evaluate(env.bind(function, call)),
              call.node,
              env.bind(function, call),
            ),
        ],
        false,
      );
    }
    return here;
  }

  return walk(const Env(), sink, const {}).$1;
}
