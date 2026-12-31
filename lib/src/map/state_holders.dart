/// Extracts state holders (Bloc, Cubit, Riverpod Notifiers, ChangeNotifier,
/// ValueNotifier, GetX), Bloc event handlers, and Riverpod providers.
library;

import 'package:analyzer/dart/ast/ast.dart';

import '../types/analysis.dart';
import 'ir_types.dart';
import 'project_adapters.dart';
import 'signals_state.dart';
import 'symbol_index.dart';

export 'triggers_trace.dart';

/// A method on a state holder, with its emitted states and notify count.
class LogicMethod {
  const LogicMethod({
    required this.name,
    required this.line,
    required this.emits,
    required this.notifyCount,
  });

  final String name;
  final int line;
  final List<String> emits;
  final int notifyCount;
}

/// A Bloc `on<Event>(handler)` registration.
class BlocEventHandler {
  const BlocEventHandler({required this.event, required this.handler});

  final String event;
  final String? handler;
}

/// A detected state/logic holder class.
class LogicHolder {
  LogicHolder({
    required this.name,
    required this.kind,
    required this.extendsOrFields,
    required this.file,
    required this.line,
    this.methods = const [],
    this.events = const [],
    this.dependencies = const [],
    this.states = const [],
    this.providerName,
  });

  final String name;
  final String kind;
  final String? extendsOrFields;
  final String file;
  final int line;
  List<LogicMethod> methods;
  List<BlocEventHandler> events;
  List<String> dependencies;
  List<String> states;
  String? providerName;
}

/// A detected Riverpod provider variable.
class ProviderInfo {
  const ProviderInfo({
    required this.name,
    required this.kind,
    required this.targetType,
    required this.autoDispose,
    required this.family,
    required this.file,
    required this.line,
  });

  final String name;
  final String kind;
  final String targetType;
  final bool autoDispose;
  final bool family;
  final String file;
  final int line;
}

/// Extracts Riverpod providers early so [SymbolIndex.providerTypes] is
/// populated before API/storage tracing and type inference run.
Map<String, ProviderInfo> extractProviders(SymbolIndex index) {
  final providers = <String, ProviderInfo>{};
  for (final entry in index.vars.entries) {
    final src = entry.value.source ?? '';
    final match = _providerPattern.firstMatch(src);
    if (match == null) continue;
    final kind = '${match.group(1) ?? ''}Provider';
    final rawType = (match.group(4) ?? '').split(',').first.trim();
    final ctorMatch = _newTearoffPattern.firstMatch(src);
    final targetType = ctorMatch != null ? ctorMatch.group(1)! : rawType;
    providers[entry.key] = ProviderInfo(
      name: entry.key,
      kind: kind,
      targetType: targetType,
      autoDispose: match.group(2) != null,
      family: match.group(3) != null,
      file: entry.value.file,
      line: entry.value.line,
    );
    index.providerTypes[entry.key] = targetType;
  }
  return providers;
}

/// Extracts all state holder classes and populates their methods, events,
/// dependencies, and emitted states.
(Map<String, LogicHolder>, Map<(String, String), String?>)
extractLogicAndEvents(
  SymbolIndex index,
  Project project, [
  List<StateAdapter> bases = const [],
]) {
  final logic = _extractLogicHolders(index, project, bases);
  final events = _extractBlocEvents(index, logic);
  _populateLogicDetails(index, logic, events);
  return (logic, events);
}

/// Strips leading/trailing `<` and `>` characters from a generic type argument
/// string.
String stripTypeAngles(String value) {
  var start = 0;
  var end = value.length;
  while (start < end && (value[start] == '<' || value[start] == '>')) {
    start++;
  }
  while (end > start && (value[end - 1] == '<' || value[end - 1] == '>')) {
    end--;
  }
  return value.substring(start, end);
}

/// Strips leading `const ` and trailing `(...)` constructor call arguments.
String stripConstAndParens(String value) =>
    value.replaceAll(_constOrParenPattern, '');

Map<String, LogicHolder> _extractLogicHolders(
  SymbolIndex index,
  Project project,
  List<StateAdapter> bases,
) {
  final logic = <String, LogicHolder>{};

  for (final info in project.allClasses) {
    final cls = index.classes[info.id];
    if (cls == null || cls.isSyntheticFunction) continue;
    final kind = holderKind(project, info, bases);
    if (kind == null) continue;
    logic[cls.name] = LogicHolder(
      name: cls.name,
      kind: kind,
      extendsOrFields: kind == 'Class with signals'
          ? signalFields(project, info).map((f) => f.name).join(', ')
          : cls.superclass,
      file: cls.file,
      line: cls.line,
    );
  }

  for (final cls in index.classes.values) {
    if (cls.isSyntheticFunction ||
        logic.containsKey(cls.name) ||
        index.widgets.contains(cls.name) ||
        index.stateToWidget.containsKey(cls.name)) {
      continue;
    }
    final vnFields = [
      for (final entry in cls.fields.entries)
        if (entry.value.contains('ValueNotifier')) entry.key,
    ];
    if (vnFields.isNotEmpty) {
      logic[cls.name] = LogicHolder(
        name: cls.name,
        kind: 'Class with ValueNotifier',
        extendsOrFields: vnFields.join(', '),
        file: cls.file,
        line: cls.line,
      );
    }
  }

  return logic;
}

Map<(String, String), String?> _extractBlocEvents(
  SymbolIndex index,
  Map<String, LogicHolder> logic,
) {
  final events = <(String, String), String?>{};
  for (final name in logic.keys) {
    final cls = index.classes[name]!;
    final methodMap = cls.methodMap;
    for (final method in cls.methods) {
      for (final op in method.ops) {
        if (op.name == 'on' &&
            nonEmpty(op.typeArgs) != null &&
            op.target == null) {
          final eventName = stripTypeAngles(op.typeArgs!);
          final handler = op.positionalArgs.isNotEmpty
              ? op.positionalArgs.first
              : '';
          events[(name, eventName)] = methodMap.containsKey(handler)
              ? handler
              : null;
        }
      }
    }
  }
  return events;
}

void _populateLogicDetails(
  SymbolIndex index,
  Map<String, LogicHolder> logic,
  Map<(String, String), String?> events,
) {
  for (final entry in logic.entries) {
    final name = entry.key;
    final holder = entry.value;
    final cls = index.classes[name]!;
    final methods = <LogicMethod>[];

    for (final method in cls.methods) {
      final emits = <String>[];
      var notifyCount = 0;
      for (final op in method.ops) {
        if (op.name == 'emit') {
          final rawArg = op.positionalArgs.isNotEmpty
              ? op.positionalArgs.first
              : '?';
          emits.add(_resolveEmitType(cls, stripConstAndParens(rawArg)));
        } else if (op.name == '#set') {
          emits.add('state = ${takePrefix(op.stringLiteral ?? '', 40)}');
        } else if (op.name == 'notifyListeners') {
          notifyCount++;
        }
      }
      if (method.name.startsWith('new') ||
          method.name == 'toString' ||
          method.name == 'dispose') {
        continue;
      }
      methods.add(
        LogicMethod(
          name: method.name,
          line: method.line,
          emits: {...emits}.toList(),
          notifyCount: notifyCount,
        ),
      );
    }

    holder.methods = methods;
    holder.events = [
      for (final evEntry in events.entries)
        if (evEntry.key.$1 == name)
          BlocEventHandler(event: evEntry.key.$2, handler: evEntry.value),
    ];
    holder.dependencies = [
      for (final fieldType in cls.fields.values)
        if (index.classes.containsKey(SymbolIndex.baseType(fieldType)) &&
            SymbolIndex.baseType(fieldType) != 'String')
          fieldType,
    ];
    holder.states = {for (final m in methods) ...m.emits}.toList();
  }
}

String _resolveEmitType(IrClass cls, String emitted) {
  final match = _blocStateTypePattern.firstMatch(cls.superclass ?? '');
  if (match != null && _stateVarOrCopyWithPattern.hasMatch(emitted)) {
    return match.group(1)!;
  }
  return emitted;
}

/// The kind of state holder [cls] is, from everything it inherits from.
///
/// A widget, a `State` or a router delegate notifies listeners too, but holds
/// no application state.
String? holderKind(
  Project project,
  ClassInfo cls, [
  List<StateAdapter> bases = const [],
]) {
  if (cls.node is ExtensionDeclaration || cls.isEnum) return null;
  final supers = {...project.supertypes(cls.name)}..remove(cls.name);
  // A text, scroll or animation controller drives a control, not the app.
  if (project.isWidget(cls) ||
      supers.any(
        const {
          'State',
          'RouterDelegate',
          'TextEditingController',
          'ScrollController',
          'PageController',
          'TabController',
          'AnimationController',
        }.contains,
      )) {
    return null;
  }
  // What the project says about its own base wins over what it extends.
  for (final adapter in bases) {
    if (supers.contains(adapter.base)) return adapter.kind;
  }
  // `@riverpod class X extends _$X`: the base class is generated.
  if ((cls.annotation('riverpod') ?? cls.annotation('Riverpod')) != null &&
      (cls.superclass?.name.startsWith(r'_$') ?? false)) {
    final returns = cls.methods['build']?.returnType?.name;
    return switch (returns) {
      'Future' || 'FutureOr' => 'Riverpod AsyncNotifier',
      'Stream' => 'Riverpod StreamNotifier',
      _ => 'Riverpod Notifier',
    };
  }
  // Refena shares some of Riverpod's names, so its import decides.
  if (_refenaPackages.any(project.unitOf(cls.node).importsPackage)) {
    final base = supers.where(_refenaBase.hasMatch).firstOrNull;
    if (base != null) return 'Refena $base';
  }
  for (final (base, kind) in _holderBases) {
    // `Store` is a common name; only MobX's marks a state holder.
    if (base == 'Store' && !project.unitOf(cls.node).importsPackage('mobx')) {
      continue;
    }
    if (supers.contains(base)) return kind;
  }
  // `AutoDisposeFamilyAsyncNotifier` and the other generated-style bases.
  for (final name in supers) {
    final match = _riverpodBase.firstMatch(name);
    if (match != null) return 'Riverpod ${match[1]}';
  }
  return signalFields(project, cls).isEmpty ? null : 'Class with signals';
}

/// Base types of state holders, the most specific first.
const List<(String, String)> _holderBases = [
  ('Cubit', 'Cubit'),
  ('Bloc', 'Bloc'),
  ('StateNotifier', 'StateNotifier'),
  ('ValueNotifier', 'ValueNotifier'),
  ('ChangeNotifier', 'ChangeNotifier'),
  ('GetxController', 'GetX controller'),
  ('GetxService', 'GetX service'),
  ('Rx', 'Rx value'),
  ('Store', 'MobX store'),
];

const List<String> _refenaPackages = ['refena', 'refena_flutter'];
final RegExp _refenaBase = RegExp(
  r'^(Pure|Redux|Async|Family|FamilyAsync)?Notifier$',
);

final RegExp _riverpodBase = RegExp(
  r'^(?:AutoDispose)?(?:Family)?((?:Async|Stream)?Notifier)$',
);

final RegExp _providerPattern = RegExp(
  r'^((?:Async|Stream)?Notifier|Future|Stream|State|ChangeNotifier)?Provider(\.autoDispose)?(\.family)?\s*(?:<([^(]*)>)?\(',
);
final RegExp _newTearoffPattern = RegExp(r'\((\w+)\.new');
final RegExp _constOrParenPattern = RegExp(r'^const |\(.*');
final RegExp _blocStateTypePattern = RegExp(
  r'^(?:Bloc|Cubit)<(?:[^,<>]+,\s*)?([\w?]+)>',
);
final RegExp _stateVarOrCopyWithPattern = RegExp(
  r'^(?:state\.copyWith|[a-z]\w*)$',
);
