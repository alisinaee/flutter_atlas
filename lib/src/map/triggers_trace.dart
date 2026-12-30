/// Call-chain tracing from state holders down to API/storage calls, UI
/// triggers, button label lookup, and state observer extraction.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../types/analysis.dart';
import '../ir/ast_helpers.dart';
import 'actions.dart';
import 'api_calls.dart';
import 'ir_types.dart';
import 'project_adapters.dart';
import 'state_holders.dart';
import 'state_source.dart';
import 'storage.dart';
import 'symbol_index.dart';

/// A single step inside a call trace tree.
sealed class TraceStep {
  const TraceStep();
}

/// An `emit(...)` or `state = ...` mutation inside a trace.
class TraceEmitStep extends TraceStep {
  const TraceEmitStep({
    required this.emit,
    required this.line,
    this.condition,
    this.source,
  });

  final String emit;
  final int line;
  final String? condition;
  final String? source;
}

/// A `catch` handler inside a trace.
class TraceCatchStep extends TraceStep {
  const TraceCatchStep({required this.caught, required this.line});

  final String caught;
  final int line;
}

/// A `throw` statement inside a trace.
class TraceThrowStep extends TraceStep {
  const TraceThrowStep({
    required this.thrown,
    required this.line,
    this.condition,
  });

  final String thrown;
  final int line;
  final String? condition;
}

/// An outbound API call reached inside a trace.
class TraceApiStep extends TraceStep {
  const TraceApiStep({required this.api});

  final ApiCall api;
}

/// A local storage operation reached inside a trace.
class TraceStoreStep extends TraceStep {
  const TraceStoreStep({required this.storage});

  final StorageOp storage;
}

/// A nested method call node inside a trace.
class TraceCallNode extends TraceStep {
  TraceCallNode({
    required this.className,
    required this.methodName,
    required this.file,
    required this.line,
    required this.children,
    this.logicKind,
    this.condition,
  });

  final String className;
  final String methodName;
  final String file;
  final int line;
  final List<TraceStep> children;
  final String? logicKind;
  String? condition;
}

/// A UI callback/action that invokes a state holder method or adds a Bloc event.
class UiTrigger {
  UiTrigger({
    required this.widget,
    required this.callbackOn,
    required this.ownerMethod,
    required this.line,
    required this.file,
    required this.targetLogic,
    required this.event,
    required this.method,
    required this.condition,
    this.label,
    this.labelOwnerLine,
    this.trace,
    this.screen = '',
  });

  final String widget;
  String? callbackOn;
  final String ownerMethod;
  final int line;
  final String file;
  final String targetLogic;
  final String? event;
  final String? method;
  final String? condition;
  String? label;
  int? labelOwnerLine;
  TraceCallNode? trace;
  String screen;
}

/// A widget observing or listening to a state holder / provider / listenable.
class StateObserver {
  const StateObserver({
    required this.widget,
    required this.target,
    required this.kind,
    required this.line,
    required this.file,
  });

  final String widget;
  final String target;
  final String kind;
  final int line;
  final String file;
}

/// Combined results of state-holder, provider, trigger, and observer analysis.
class StateAnalysis {
  const StateAnalysis({
    required this.logicHolders,
    required this.providers,
    required this.providerTraces,
    required this.triggers,
    required this.observers,
  });

  final Map<String, LogicHolder> logicHolders;
  final Map<String, ProviderInfo> providers;
  final Map<String, TraceCallNode?> providerTraces;
  final List<UiTrigger> triggers;
  final List<StateObserver> observers;
}

/// `(file, line, name)` of a call to the project methods its receiver's type
/// says it runs, so a trace follows interfaces and static services.
Map<(String, int, String), List<(String, String)>> _typedCallees(
  Analysis analysis,
) {
  final callees = <(String, int, String), List<(String, String)>>{};
  for (final call in analysis.calls.calls) {
    if (call.constructed != null) continue;
    final found = [
      for (final f in analysis.calls.targets(call).take(3))
        if (!f.isAbstract)
          f.owner == null
              ? (analysis.project.idOf(f.name, f.unit), 'build')
              : (f.owner!.id, f.name),
    ];
    if (found.isEmpty) continue;
    callees[(call.unit.path, call.line, call.name)] = found;
  }
  return callees;
}

/// Analyzes state holders, events, call traces, UI triggers, and observers.
StateAnalysis analyzeState({
  required SymbolIndex index,
  required Map<String, ProviderInfo> providers,
  required Map<ApiSiteKey, ApiCall> apiCalls,
  required List<StorageOp> storageOps,
  required Analysis analysis,
  required UserActions actions,
  List<StateAdapter> stateBases = const [],
  List<StateSource> sources = const [],
}) {
  final (logic, events) = extractLogicAndEvents(
    index,
    analysis.project,
    stateBases,
  );
  for (final source in sources) {
    for (final holder in source.holders) {
      logic.putIfAbsent(holder.name, () => holder);
    }
  }
  final methodWrites = {for (final source in sources) ...source.methodWrites};
  _addEmits(logic, methodWrites);

  final storageBySite = <(String, int), StorageOp>{};
  for (final s in storageOps) {
    storageBySite.putIfAbsent((s.file, s.line), () => s);
  }

  final callees = _typedCallees(analysis);

  TraceCallNode? traceMethod(
    String className,
    String methodName, [
    Set<(String, String)> seen = const {},
    int depth = 0,
  ]) {
    final resolvedClass = index.resolveImpl(className);
    final cls = index.classes[resolvedClass];
    if (cls == null) return null;
    final method = cls.methodMap[methodName];
    if (method == null ||
        seen.contains((resolvedClass, methodName)) ||
        depth > 9) {
      return null;
    }

    final nextSeen = {...seen, (resolvedClass, methodName)};
    final children = <TraceStep>[];
    final hasNonEmptySuper = nonEmpty((cls.superclass ?? '').trim()) != null;
    final logicKind = (hasNonEmptySuper && logic.containsKey(resolvedClass))
        ? logic[resolvedClass]!.kind
        : null;

    for (final op in method.ops) {
      final opName = op.name;
      if (opName == 'emit') {
        final rawArg = op.positionalArgs.isNotEmpty
            ? op.positionalArgs.first
            : '?';
        final rawSrc = op.positionalArgs.isNotEmpty
            ? op.positionalArgs.first
            : '';
        children.add(
          TraceEmitStep(
            emit: SymbolIndex.baseType(stripConstAndParens(rawArg)),
            line: op.line,
            condition: nonEmpty(op.condition),
            source: rawSrc,
          ),
        );
      } else if (opName == '#set' && logic.containsKey(resolvedClass)) {
        children.add(
          TraceEmitStep(
            emit: 'state = ${op.stringLiteral ?? ''}',
            line: op.line,
            condition: op.condition,
          ),
        );
      } else if (opName == '#catch') {
        children.add(
          TraceCatchStep(caught: op.stringLiteral ?? '', line: op.line),
        );
      } else if (opName == '#throw') {
        children.add(
          TraceThrowStep(
            thrown: op.stringLiteral ?? '',
            line: op.line,
            condition: op.condition,
          ),
        );
      } else if (apiCalls[(resolvedClass, methodName, op.line)]
          case final api?) {
        if (!children.any((c) => c is TraceApiStep && c.api == api)) {
          children.add(TraceApiStep(api: api));
        }
      } else if (storageBySite[(cls.file, op.line)] case final storage?) {
        if (!children.any((c) => c is TraceStoreStep && c.storage == storage)) {
          children.add(TraceStoreStep(storage: storage));
        }
      } else {
        String? targetType;
        var targetMethod = opName;
        final typed = callees[(cls.file, op.line, opName)];
        if (typed != null) {
          for (final (owner, name) in typed) {
            final child = traceMethod(owner, name, nextSeen, depth + 1);
            if (child != null) {
              child.condition = op.condition;
              children.add(child);
            }
          }
        } else if (op.target == null && cls.fields.containsKey(opName)) {
          targetType = index.resolveImpl(cls.fields[opName]!);
          targetMethod = 'call';
        } else if (opName == 'call' &&
            op.target != null &&
            cls.fields.containsKey(op.target)) {
          targetType = index.resolveImpl(cls.fields[op.target]!);
          targetMethod = 'call';
        } else if ((op.target == null || op.target == 'this') &&
            cls.methodMap.containsKey(opName) &&
            opName != methodName) {
          targetType = resolvedClass;
        } else if (nonEmpty(op.target) != null) {
          targetType = index.inferType(resolvedClass, method, op.target);
        }

        if (targetType != null) {
          final child = traceMethod(
            targetType,
            targetMethod,
            nextSeen,
            depth + 1,
          );
          if (child != null) {
            child.condition = op.condition;
            children.add(child);
          }
        }
      }
    }

    for (final write
        in methodWrites[(resolvedClass, methodName)] ??
            const <({int line, String detail})>[]) {
      children.add(TraceEmitStep(emit: write.detail, line: write.line));
    }

    return TraceCallNode(
      className: resolvedClass,
      methodName: methodName,
      file: cls.file,
      line: method.line,
      children: children,
      logicKind: logicKind,
    );
  }

  final triggers = _extractTriggers(
    index,
    analysis,
    actions,
    logic,
    events,
    traceMethod,
  );
  triggers.addAll(_writeTriggers(index, analysis, actions, logic));
  final observers = [
    ..._extractObservers(index, providers),
    for (final source in sources)
      for (final o in source.observers)
        StateObserver(
          widget: index.ownerWidget(o.widget),
          target: o.target,
          kind: o.kind,
          line: o.line,
          file: o.file,
        ),
  ];

  final providerTraces = <String, TraceCallNode?>{};
  for (final entry in providers.entries) {
    final targetBase = SymbolIndex.baseType(entry.value.targetType);
    providerTraces[entry.key] = logic.containsKey(targetBase)
        ? traceMethod(targetBase, 'build')
        : traceMethod('var:${entry.key}', 'build');
    if (logic.containsKey(targetBase)) {
      logic[targetBase]!.providerName ??= entry.key;
    }
  }

  return StateAnalysis(
    logicHolders: logic,
    providers: providers,
    providerTraces: providerTraces,
    triggers: stableSort(triggers, _compareTriggerSites),
    observers: observers,
  );
}

/// Lists, with each method of a holder class, the state it writes.
void _addEmits(
  Map<String, LogicHolder> logic,
  Map<(String, String), List<({int line, String detail})>> writes,
) {
  for (final holder in logic.values) {
    holder.methods = [
      for (final method in holder.methods)
        if (writes[(holder.name, method.name)] case final found?)
          LogicMethod(
            name: method.name,
            line: method.line,
            emits: {
              ...method.emits,
              for (final write in found) write.detail,
            }.toList(),
            notifyCount: method.notifyCount,
          )
        else
          method,
    ];
  }
}

/// The triggers of writes that are not calls of a holder method.
Iterable<UiTrigger> _writeTriggers(
  SymbolIndex index,
  Analysis analysis,
  UserActions actions,
  Map<String, LogicHolder> logic,
) sync* {
  final seen = <(String, int, String)>{};
  for (final action in actions.writes) {
    final write = action.write;
    final holder = logic[write.holder];
    final file = analysis.project.unitOf(action.at).path;
    final line = analysis.project.lineOf(action.at);
    if (holder == null || !seen.add((file, line, write.detail))) continue;
    final callback = action.callback;
    yield UiTrigger(
      widget: index.ownerWidget(action.widget.id),
      callbackOn: callback == null ? null : callbackLabel(callback),
      ownerMethod: analysis.project.enclosingFunction(action.at)?.name ?? '',
      line: line,
      file: file,
      targetLogic: write.holder,
      event: write.event,
      method: write.method,
      condition: findEnclosingBranch(action.at).ifCondition,
      label: callback == null ? null : controlText(callback),
      labelOwnerLine: callback == null
          ? null
          : analysis.project.lineOf(callback.parent!),
      trace: TraceCallNode(
        className: write.holder,
        methodName: write.method,
        file: holder.file,
        line: holder.line,
        logicKind: holder.kind,
        children: [TraceEmitStep(emit: write.detail, line: line)],
      ),
    );
  }
}

/// Finds a human-readable button/control label near [line] inside [widget]
/// for a callback like `ElevatedButton.onPressed`.
String? findButtonLabel(
  SymbolIndex index,
  String widget,
  int line,
  String? callbackOn,
) => findButtonLabelWithSite(index, widget, line, callbackOn).$1;

/// Like [findButtonLabel], also returning the source line of the owning
/// button/control widget op so callers can tell whether two triggers belong to
/// the same control instance.
(String?, int?) findButtonLabelWithSite(
  SymbolIndex index,
  String widget,
  int line,
  String? callbackOn,
) {
  if (nonEmpty(callbackOn) == null) return (null, null);
  final dotIdx = callbackOn!.lastIndexOf('.');
  if (dotIdx < 0) return (null, null);
  final ownerWidgetName = callbackOn.substring(0, dotIdx);

  final ops = index.widgetOps[widget] ?? const <OwnedOp>[];
  IrOp? ownerOp;
  for (final owned in ops) {
    if (owned.op.name == ownerWidgetName && owned.op.line <= line) {
      ownerOp = owned.op;
    }
  }
  if (ownerOp == null) return (null, null);

  for (final key in _labelNamedArgs) {
    final val = nonEmpty(ownerOp.namedStrings[key]);
    if (val != null) return (val, ownerOp.line);
  }

  for (final owned in ops) {
    final x = owned.op;
    if (x.name == 'Text' &&
        x.enclosingWidgets.contains(ownerWidgetName) &&
        (x.line - line).abs() < 30 &&
        x.line >= ownerOp.line &&
        nonEmpty(x.stringLiteral) != null) {
      return (x.stringLiteral, ownerOp.line);
    }
  }

  return (ownerOp.stringLiteral, ownerOp.line);
}

/// Collects all `"VERB URL"` strings from API steps reachable under [node].
List<String> collectTraceApis(TraceCallNode? node) {
  final result = <String>[];
  if (node == null) return result;
  void walk(TraceCallNode current) {
    for (final step in current.children) {
      if (step is TraceApiStep) {
        result.add('${step.api.verb} ${step.api.url ?? 'None'}');
      } else if (step is TraceCallNode) {
        walk(step);
      }
    }
  }

  walk(node);
  return result;
}

List<UiTrigger> _extractTriggers(
  SymbolIndex index,
  Analysis analysis,
  UserActions actions,
  Map<String, LogicHolder> logic,
  Map<(String, String), String?> events,
  TraceCallNode? Function(String, String) traceMethod,
) {
  final triggers = <UiTrigger>[];
  final seen = <(String, String, int, String)>{};
  for (final action in actions.actions) {
    final holder = action.holder.id;
    if (!logic.containsKey(holder)) continue;
    var method = action.method;
    String? event;
    if (method == 'add') {
      final name = _eventName(analysis, action.argument);
      if (name != null && events.containsKey((holder, name))) {
        event = name;
        method = events[(holder, name)] ?? method;
      }
    }
    final widget = index.ownerWidget(action.widget.id);
    final file = analysis.project.unitOf(action.at).path;
    final line = analysis.project.lineOf(action.at);
    final callback = action.callback;
    if (!seen.add((widget, file, line, '$holder.$method'))) continue;
    triggers.add(
      UiTrigger(
        widget: widget,
        callbackOn: callback == null ? null : callbackLabel(callback),
        ownerMethod: analysis.project.enclosingFunction(action.at)?.name ?? '',
        line: line,
        file: file,
        targetLogic: holder,
        event: event,
        method: method,
        condition: findEnclosingBranch(action.at).ifCondition,
        label: callback == null ? null : controlText(callback),
        labelOwnerLine: callback == null
            ? null
            : analysis.project.lineOf(callback.parent!),
        trace: traceMethod(holder, method),
      ),
    );
  }

  // The prototype iterated a hash set of widgets, so ties at the later
  // top-45 cut were arbitrary. Sort so the output is reproducible.
  return stableSort(triggers, _compareTriggerSites);
}

/// The event class an argument of `bloc.add` builds, following the redirect of
/// a `const factory Event.name() = _Name;`.
String? _eventName(Analysis analysis, Expression? argument) {
  if (argument == null) return null;
  final call = analysis.calls.callAt(argument);
  if (call == null) return analysis.resolver.typeOf(argument)?.name;
  final constructed = call.constructed;
  if (constructed == null) return null;
  final ctor = analysis.project
      .classNamed(constructed)
      ?.constructors[call.name];
  final node = ctor?.node;
  final redirected = node is ConstructorDeclaration
      ? node.redirectedConstructor?.type.name.lexeme
      : null;
  return redirected ??
      (call.name.isEmpty ? constructed : '$constructed.${call.name}');
}

int _compareTriggerSites(UiTrigger a, UiTrigger b) {
  final byFile = a.file.compareTo(b.file);
  if (byFile != 0) return byFile;
  if (a.line != b.line) return a.line.compareTo(b.line);
  final byWidget = a.widget.compareTo(b.widget);
  if (byWidget != 0) return byWidget;
  final byMethod = (a.method ?? '').compareTo(b.method ?? '');
  if (byMethod != 0) return byMethod;
  return (a.event ?? '').compareTo(b.event ?? '');
}

List<StateObserver> _extractObservers(
  SymbolIndex index,
  Map<String, ProviderInfo> providers,
) {
  final observers = <StateObserver>[];
  for (final widget in index.widgets) {
    for (final owned in index.widgetOps[widget] ?? const <OwnedOp>[]) {
      final op = owned.op;
      if (_blocWidgets.contains(op.name) && nonEmpty(op.typeArgs) != null) {
        final target = stripTypeAngles(op.typeArgs!).split(',').first;
        observers.add(
          StateObserver(
            widget: widget,
            target: target,
            kind: op.name,
            line: op.line,
            file: owned.file,
          ),
        );
      }
      if (_refWatchMethods.contains(op.name) && (op.target ?? '') == 'ref') {
        final arg0 = op.positionalArgs.isNotEmpty
            ? op.positionalArgs.first
            : '';
        final m = _leadingWordPattern.firstMatch(arg0);
        if (m != null && providers.containsKey(m.group(1))) {
          observers.add(
            StateObserver(
              widget: widget,
              target: m.group(1)!,
              kind: 'ref.${op.name}',
              line: op.line,
              file: owned.file,
            ),
          );
        }
      }
      if (_listenableWidgets.contains(op.name)) {
        final rawTarget =
            nonEmpty(op.namedArgs['valueListenable']) ??
            (op.positionalArgs.isNotEmpty ? op.positionalArgs.first : '?');
        observers.add(
          StateObserver(
            widget: widget,
            target: takePrefix(rawTarget, 60),
            kind: op.name,
            line: op.line,
            file: owned.file,
          ),
        );
      }
    }
  }
  return observers;
}

const List<String> _labelNamedArgs = [
  'titleText',
  'label',
  'text',
  'title',
  'tooltip',
  'hint',
];

const Set<String> _blocWidgets = {
  'BlocBuilder',
  'BlocListener',
  'BlocConsumer',
  'BlocSelector',
};

const Set<String> _refWatchMethods = {'watch', 'listen', 'select'};

const Set<String> _listenableWidgets = {
  'ValueListenableBuilder',
  'ListenableBuilder',
  'watchX',
  'AnimatedBuilder',
  'watchIt',
};

final RegExp _leadingWordPattern = RegExp(r'^(\w+)');
