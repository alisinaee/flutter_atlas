/// Which parts of the app can start each request: the widget, state holder or
/// provider that calls the function sending it, through any repositories and
/// services in between. A call on an interface counts for every class that
/// implements it, so a listed place can reach the request but need not always.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../ir/ast_helpers.dart';
import '../types/analysis.dart';
import 'api_calls.dart';
import 'screens_nav.dart';
import 'sinks.dart';
import 'symbol_index.dart';
import 'triggers_trace.dart';

/// A place that starts a request. [on] is the callback it is written in,
/// [text] the label of that control and [condition] the test around it.
typedef ApiUse = ({
  String file,
  int line,
  String cls,
  String? on,
  String? text,
  String? condition,
});

/// How many functions may lie between a request and what starts it.
const int _maxHops = 5;

/// The most starting places listed for one request.
const int _maxUses = 60;

/// Finds what starts the request sent at each of [sites]. A state holder of
/// [holders] ends the search: its own callers are the map's triggers.
Map<ApiSiteKey, List<ApiUse>> findApiUses({
  required SymbolIndex index,
  required Analysis analysis,
  required Map<AstNode, ApiSiteKey> sites,
  required Set<String> holders,
}) {
  final finder = _UseFinder(index, analysis, holders);
  return {
    for (final MapEntry(key: site, value: key) in sites.entries)
      key: finder.usesOf(site),
  };
}

class _UseFinder {
  _UseFinder(this.index, this.analysis, this.holders);

  final SymbolIndex index;
  final Analysis analysis;
  final Set<String> holders;

  /// The places that run a function, by its declaration.
  final Map<AstNode, List<AstNode>> _runs = {};

  /// What starts the request sent at [site], in source order.
  List<ApiUse> usesOf(AstNode site) {
    final sender = analysis.project.enclosingFunction(site);
    // Written in a widget, a state holder or a provider: it starts itself.
    if (sender == null || _starts(site)) return [_use(site)];
    final found = <(String, int), ApiUse>{};
    final seen = <AstNode>{};
    var functions = [sender];
    for (var hop = 0; hop < _maxHops && functions.isNotEmpty; hop++) {
      final next = <FunctionInfo>[];
      for (final function in functions) {
        if (!seen.add(function.node)) continue;
        for (final at in _runsOf(function)) {
          final caller = analysis.project.enclosingFunction(at);
          if (caller == null || _starts(at) || _runsOf(caller).isEmpty) {
            final use = _use(at);
            found[(use.file, use.line)] ??= use;
          } else {
            next.add(caller);
          }
        }
      }
      functions = next;
    }
    final uses = found.values.toList()..sort(_bySource);
    return uses.take(_maxUses).toList();
  }

  /// Whether code at [at] belongs to a widget or a state holder.
  bool _starts(AstNode at) {
    final cls = ownerOf(analysis, index, at).cls;
    return index.widgets.contains(cls) ||
        index.stateToWidget.containsKey(cls) ||
        holders.contains(cls);
  }

  /// The calls of [function], and where it is handed over without a call.
  List<AstNode> _runsOf(FunctionInfo function) =>
      _runs[function.node] ??= _findRuns(function);

  List<AstNode> _findRuns(FunctionInfo function) {
    final owner = function.owner;
    return [
      for (final call in analysis.calls.callersOf(function.node)) call.node,
      if (owner != null)
        for (final read in analysis.memberReads({function.name}))
          if (analysis.project.isA(
            analysis.resolver.typeOf(read.target)?.name,
            owner.name,
          ))
            read.node,
    ];
  }

  ApiUse _use(AstNode at) {
    final project = analysis.project;
    final owner = ownerOf(analysis, index, at).cls;
    final cls = index.stateToWidget[owner] ?? owner;
    final line = project.lineOf(at);
    final on = callbackOn(analysis, at);
    return (
      file: project.unitOf(at).path,
      line: line,
      cls: cls.startsWith('var:') ? cls.substring('var:'.length) : cls,
      on: on,
      text: on == null ? null : findButtonLabel(index, cls, line, on),
      condition: findEnclosingBranch(at).ifCondition,
    );
  }
}

int _bySource(ApiUse a, ApiUse b) {
  final byFile = a.file.compareTo(b.file);
  return byFile != 0 ? byFile : a.line.compareTo(b.line);
}
