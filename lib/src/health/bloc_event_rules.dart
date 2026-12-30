import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';

import '../atlas.dart';
import 'context.dart';
import 'health.dart';
import 'library_files.dart';

/// Reports events a `Bloc` can receive but has no `on<Event>` handler for.
class BlocEventUnhandledRule extends Rule {
  const BlocEventUnhandledRule();

  @override
  String get id => 'bloc-event-unhandled';

  @override
  String get summary =>
      'A Bloc event has no on<Event> handler, so adding it throws a StateError.';

  @override
  Iterable<Finding> run(RuleContext context) sync* {
    final files = context.parsedProject();
    if (files == null) return;
    final project = _Project.read(files);
    final blocs = [
      for (final type in project.classes.values) ?project.asBloc(type),
    ]..sort((a, b) => a.type.name.compareTo(b.type.name));

    final reported = <String>{};
    for (final bloc in blocs) {
      final sealed = project.classes[bloc.eventType]!.isSealed;
      for (final event in project.family(bloc.eventType)) {
        final added = project.added[event.name] ?? const <Evidence>[];
        if (event.isAbstract || (added.isEmpty && !sealed)) continue;
        if (project.mayBeHandled(event, blocs)) continue;
        if (!reported.add(event.name)) continue;
        yield _finding(bloc, event, added);
      }
    }
  }

  Finding _finding(_Bloc bloc, _Class event, List<Evidence> added) {
    final name = bloc.type.name;
    return Finding(
      rule: id,
      severity: added.isEmpty ? Severity.note : Severity.bug,
      title: '$name has no handler for ${event.name}',
      detail: added.isEmpty
          ? '${event.name} belongs to the sealed ${bloc.eventType} events of '
                '$name, but no on<> handler covers it.'
          : '${event.name} is added to a bloc, but neither $name nor a parent '
                'class registers on<${event.name}> or a handler for its supertypes.',
      evidence: dedupeEvidence([
        Evidence(bloc.type.file, bloc.type.line),
        Evidence(event.file, event.line),
        ...added,
      ]),
      fix:
          'Register on<${event.name}>(...) in $name, or remove the event if it is not used.',
    );
  }
}

/// One class declaration of the project.
class _Class {
  _Class(this.name, this.node, this.file, this.line);

  final String name;
  final ClassDeclaration node;
  final String file;
  final int line;

  bool get isSealed => node.sealedKeyword != null;
  bool get isAbstract => isSealed || node.abstractKeyword != null;

  NamedType? get superclass => node.extendsClause?.superclass;

  List<String> get supertypes => [
    ?superclass?.name.lexeme,
    for (final type in node.implementsClause?.interfaces ?? const <NamedType>[])
      type.name.lexeme,
    for (final type in node.withClause?.mixinTypes ?? const <NamedType>[])
      type.name.lexeme,
  ];

  List<String> get typeParameters => [
    for (final parameter
        in node.namePart.typeParameters?.typeParameters ??
            const <TypeParameter>[])
      parameter.name.lexeme,
  ];
}

/// A concrete bloc with the event types its own chain registers.
class _Bloc {
  _Bloc(this.type, this.eventType, this.handled, {required this.isUnsure});

  final _Class type;
  final String eventType;
  final Set<String> handled;

  /// Handlers may be registered in a way that cannot be read.
  final bool isUnsure;
}

class _Project {
  _Project(this.classes, this.mixins, this.ambiguous, this.added, this.generic);

  factory _Project.read(Map<String, ParseStringResult> files) {
    final classes = <String, _Class>{};
    final ambiguous = <String>{};
    final mixins = <String, MixinDeclaration>{};
    for (final MapEntry(key: path, value: parsed) in files.entries) {
      for (final node in parsed.unit.declarations) {
        if (node is MixinDeclaration) {
          final name = node.name.lexeme;
          if (mixins.containsKey(name)) ambiguous.add(name);
          mixins[name] = node;
        }
        if (node is! ClassDeclaration) continue;
        final name = node.namePart.typeName.lexeme;
        final line = parsed.lineInfo.getLocation(node.namePart.offset);
        if (classes.containsKey(name)) ambiguous.add(name);
        classes[name] = _Class(name, node, path, line.lineNumber);
      }
    }
    final added = <String, List<Evidence>>{};
    final generic = <String>{};
    for (final MapEntry(key: path, value: parsed) in files.entries) {
      parsed.unit.accept(
        _Calls(
          onAdd: (name, offset) => (added[name] ??= []).add(
            Evidence(path, parsed.lineInfo.getLocation(offset).lineNumber),
          ),
          onTypeArgument: generic.add,
        ),
      );
    }
    return _Project(classes, mixins, ambiguous, added, generic);
  }

  final Map<String, _Class> classes;

  final Map<String, MixinDeclaration> mixins;

  /// Names declared more than once; which one is meant cannot be told.
  final Set<String> ambiguous;

  /// Where each class is constructed directly inside an `add(...)` call.
  final Map<String, List<Evidence>> added;

  /// Types passed as a type argument to some call other than `on`, such as a
  /// helper that registers the handler.
  final Set<String> generic;

  static const Set<String> _roots = {'Bloc', 'HydratedBloc', 'ReplayBloc'};

  /// [type] as a bloc when its whole superclass chain can be read.
  _Bloc? asBloc(_Class type) {
    if (type.isAbstract ||
        classes.values.any((c) => c.superclass?.name.lexeme == type.name)) {
      return null;
    }
    final chain = <_Class>[type];
    var arguments = <String, String>{};
    while (true) {
      final current = chain.last;
      final superclass = current.superclass;
      if (superclass == null) return null;
      final name = superclass.name.lexeme;
      final passed = [
        for (final a
            in superclass.typeArguments?.arguments ?? const <TypeAnnotation>[])
          a is NamedType ? arguments[a.name.lexeme] ?? a.name.lexeme : '?',
      ];
      if (_roots.contains(name)) {
        final event = passed.firstOrNull;
        if (event == null || !classes.containsKey(event)) return null;
        return _read(type, event, chain);
      }
      final parent = classes[name];
      if (parent == null ||
          ambiguous.contains(name) ||
          chain.contains(parent)) {
        return null;
      }
      arguments = {
        for (var i = 0; i < parent.typeParameters.length; i++)
          if (i < passed.length) parent.typeParameters[i]: passed[i],
      };
      chain.add(parent);
    }
  }

  _Bloc _read(_Class type, String event, List<_Class> chain) {
    final registrations = _Registrations();
    var unsure = ambiguous.contains(event) || ambiguous.contains(type.name);
    final methods = <String>{};
    for (final link in chain) {
      link.node.body.accept(registrations);
      for (final type
          in link.node.withClause?.mixinTypes ?? const <NamedType>[]) {
        unsure |= !_isPlainMixin(type.name.lexeme, methods);
      }
      final body = link.node.body;
      if (body is! BlockClassBody) continue;
      for (final method in body.members.whereType<MethodDeclaration>()) {
        methods.add(method.name.lexeme);
      }
    }
    final parameters = {for (final link in chain) ...link.typeParameters};
    unsure |=
        registrations.handled.isEmpty ||
        registrations.isDynamic ||
        registrations.handled.any(parameters.contains) ||
        registrations.genericCalls.any((m) => !methods.contains(m)) ||
        // Old-style or overridden dispatch handles events without `on`.
        methods.contains('mapEventToState') ||
        methods.contains('add');
    return _Bloc(type, event, registrations.handled, isUnsure: unsure);
  }

  /// Whether mixing in [name] cannot change which events are handled. Its
  /// method names are added to [methods].
  bool _isPlainMixin(String name, Set<String> methods) {
    if (name == 'HydratedMixin') return true;
    final mixin = mixins[name];
    if (mixin == null || ambiguous.contains(name)) return false;
    final registrations = _Registrations();
    mixin.body.accept(registrations);
    final declared = {
      for (final m in mixin.body.members.whereType<MethodDeclaration>())
        m.name.lexeme,
    };
    methods.addAll(declared);
    return registrations.handled.isEmpty &&
        !registrations.isDynamic &&
        !declared.contains('mapEventToState') &&
        !declared.contains('add');
  }

  /// [name] and every supertype of it declared in the project.
  Set<String> ancestors(String name) {
    final seen = <String>{};
    final queue = [name];
    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      if (!seen.add(current)) continue;
      queue.addAll(classes[current]?.supertypes ?? const []);
    }
    return seen;
  }

  /// [root] and its subtypes.
  Iterable<_Class> family(String root) =>
      classes.values.where((c) => ancestors(c.name).contains(root));

  /// Which bloc an `add` reaches is unknown, so any bloc that accepts [event]
  /// may be the one that handles it.
  bool mayBeHandled(_Class event, List<_Bloc> blocs) {
    final types = ancestors(event.name);
    if (ambiguous.contains(event.name) || types.any(generic.contains)) {
      return true;
    }
    return blocs.any(
      (bloc) =>
          types.contains(bloc.eventType) &&
          (bloc.isUnsure || bloc.handled.any(types.contains)),
    );
  }
}

/// `on<T>(...)` calls inside a bloc class.
class _Registrations extends RecursiveAstVisitor<void> {
  final Set<String> handled = {};

  /// Other calls on the bloc itself that take a type argument.
  final Set<String> genericCalls = {};
  bool isDynamic = false;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final target = node.target;
    final arguments = node.typeArguments?.arguments;
    if (target == null || target is ThisExpression) {
      if (node.methodName.name == 'on') {
        final type = arguments?.firstOrNull;
        if (type is NamedType) {
          handled.add(type.name.lexeme);
        } else {
          isDynamic = true;
        }
      } else if (arguments != null) {
        genericCalls.add(node.methodName.name);
      }
    }
    // `register(this)` may add handlers from outside the class.
    if (node.argumentList.arguments.any(
      (a) => a.argumentExpression is ThisExpression,
    )) {
      isDynamic = true;
    }
    super.visitMethodInvocation(node);
  }
}

/// Project-wide `add(Event())` calls and type arguments of other calls.
class _Calls extends RecursiveAstVisitor<void> {
  _Calls({required this.onAdd, required this.onTypeArgument});

  final void Function(String name, int offset) onAdd;
  final void Function(String type) onTypeArgument;

  @override
  void visitMethodInvocation(MethodInvocation node) {
    final name = node.methodName.name;
    final arguments = node.argumentList.arguments;
    if (name == 'add' && arguments.length == 1) {
      final created = _constructed(arguments.first.argumentExpression);
      if (created != null) onAdd(created, node.offset);
    }
    if (name != 'on' && node.target != null) {
      for (final type
          in node.typeArguments?.arguments ?? const <TypeAnnotation>[]) {
        // `context.read<SomeEvent>` is not a registration, but stays silent.
        if (type is NamedType) onTypeArgument(type.name.lexeme);
      }
    }
    super.visitMethodInvocation(node);
  }

  /// The class that `Foo()`, `const Foo()` or `Foo.named()` creates.
  String? _constructed(Expression value) {
    if (value is InstanceCreationExpression) {
      final type = value.constructorName.type;
      // Without resolution `const Foo.named()` reads as `prefix.Type`.
      return type.importPrefix?.name.lexeme ?? type.name.lexeme;
    }
    if (value is! MethodInvocation) return null;
    final target = value.target;
    if (target == null) return value.methodName.name;
    return target is SimpleIdentifier ? target.name : null;
  }
}
