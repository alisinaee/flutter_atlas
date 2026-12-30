/// Symbol table, inheritance graph, widget classification, composition graph,
/// and best-effort expression type inference built from IR files.
library;

import 'ir_types.dart';

/// A widget or helper-function operation enriched with its owning class/method
/// and source file.
class OwnedOp {
  const OwnedOp({
    required this.op,
    required this.ownerClass,
    required this.ownerMethod,
    required this.file,
  });

  final IrOp op;
  final String ownerClass;
  final String ownerMethod;
  final String file;
}

/// A class, method, and operation tuple used when iterating over every
/// operation in the codebase.
class ClassMethodOp {
  const ClassMethodOp({
    required this.cls,
    required this.method,
    required this.op,
  });

  final IrClass cls;
  final IrMethod method;
  final IrOp op;
}

/// Indexed symbols across an entire Flutter project's IR.
class SymbolIndex {
  SymbolIndex._({
    required this.files,
    required this.classes,
    required this.functions,
    required this.vars,
    required this.refs,
    required this.subtypes,
    required this.stateToWidget,
    required this.widgets,
    required this.widgetOps,
    required this.helperFunctions,
    required this.composition,
    required this.getters,
    required this.providerTypes,
  });

  /// All parsed IR files.
  final List<IrFile> files;

  /// All classes, plus synthetic class wrappers for top-level functions whose
  /// names do not collide with a real class.
  final Map<String, IrClass> classes;

  /// All top-level functions indexed by name.
  final Map<String, IrMethod> functions;

  /// All top-level and static variables indexed by name.
  final Map<String, IrVar> vars;

  /// All qualified references across all files.
  final List<IrRef> refs;

  /// Base type name -> direct subclasses/implementers.
  final Map<String, List<String>> subtypes;

  /// `State<W>` (or `ConsumerState<W>`) class name -> widget class name `W`.
  final Map<String, String> stateToWidget;

  /// Names of all detected Flutter widget classes.
  final Set<String> widgets;

  /// Flattened operations for every widget (including its `State` class) and
  /// every top-level helper function.
  final Map<String, List<OwnedOp>> widgetOps;

  /// Top-level helper functions not colliding with a class name.
  final Map<String, List<OwnedOp>> helperFunctions;

  /// Widget / helper function -> widgets & helper functions it instantiates
  /// or calls.
  final Map<String, Set<String>> composition;

  /// Simple top-level getter/function name -> returned class name.
  final Map<String, String> getters;

  /// Riverpod provider variable name -> base target type name (populated once
  /// providers are extracted).
  final Map<String, String> providerTypes;

  /// Builds a [SymbolIndex] from parsed [IrFile]s.
  factory SymbolIndex.build(List<IrFile> files) {
    final classes = <String, IrClass>{};
    final functions = <String, IrMethod>{};
    final vars = <String, IrVar>{};
    final refs = <IrRef>[];

    for (final file in files) {
      for (final cls in file.classes) {
        classes.putIfAbsent(cls.name, () => cls);
      }
      for (final fn in file.funcs) {
        functions[fn.name] = fn;
      }
      for (final v in file.vars) {
        vars[v.name] = v;
      }
      refs.addAll(file.refs);
    }

    final subtypes = <String, List<String>>{};
    for (final cls in classes.values) {
      final bases = <String>[
        ...cls.interfaces,
        if (nonEmpty(cls.superclass) != null) cls.superclass!,
      ];
      for (final b in bases) {
        subtypes.putIfAbsent(baseType(b), () => <String>[]).add(cls.name);
      }
    }

    final stateToWidget = <String, String>{};
    for (final cls in classes.values) {
      final match = _stateSuperPattern.firstMatch(cls.superclass ?? '');
      if (match != null) {
        stateToWidget[cls.name] = match.group(1)!;
      }
    }

    bool isWidgetClass(String name, [int depth = 0]) {
      final cls = classes[name];
      if (cls == null || depth > 5) return false;
      final sup = baseType(cls.superclass);
      if (_widgetBases.contains(sup)) return true;
      if (isWidgetClass(sup, depth + 1)) return true;
      return nonEmpty(cls.superclass) != null &&
          _widgetSuffixPattern.hasMatch(sup);
    }

    final widgets = <String>{
      for (final name in classes.keys)
        if (isWidgetClass(name)) name,
    };

    final widgetOps = <String, List<OwnedOp>>{};
    for (final widget in widgets) {
      final ops = <OwnedOp>[];
      final related = <String>[
        widget,
        for (final entry in stateToWidget.entries)
          if (entry.value == widget) entry.key,
      ];
      for (final clsName in related) {
        final cls = classes[clsName]!;
        for (final method in cls.methods) {
          for (final op in method.ops) {
            ops.add(
              OwnedOp(
                op: op,
                ownerClass: clsName,
                ownerMethod: method.name,
                file: cls.file,
              ),
            );
          }
        }
      }
      widgetOps[widget] = ops;
    }

    final composition = <String, Set<String>>{};
    for (final widget in widgets) {
      final children = <String>{};
      for (final owned in widgetOps[widget]!) {
        final head = owned.op.name.split('.').first;
        if (widgets.contains(head) && head != widget) {
          children.add(head);
        }
      }
      composition[widget] = children;
    }

    final helperFunctions = <String, List<OwnedOp>>{};
    for (final entry in functions.entries) {
      if (!classes.containsKey(entry.key)) {
        final fn = entry.value;
        helperFunctions[entry.key] = [
          for (final op in fn.ops)
            OwnedOp(
              op: op,
              ownerClass: entry.key,
              ownerMethod: entry.key,
              file: fn.file,
            ),
        ];
      }
    }

    Set<String> calledHelpers(List<OwnedOp> ops) => {
      for (final owned in ops)
        if (helperFunctions.containsKey(owned.op.name) &&
            nonEmpty(owned.op.target) == null)
          owned.op.name,
    };

    for (final widget in widgets) {
      composition[widget]!.addAll(calledHelpers(widgetOps[widget]!));
    }
    for (final entry in helperFunctions.entries) {
      widgetOps[entry.key] = entry.value;
      final children = <String>{
        for (final owned in entry.value)
          if (widgets.contains(owned.op.name.split('.').first))
            owned.op.name.split('.').first,
        ...calledHelpers(entry.value),
      }..remove(entry.key);
      composition[entry.key] = children;
    }

    // Add top-level functions as synthetic classes for uniform scanning
    // (matches Python's `C[n] = ...` after widget/logic discovery).
    for (final entry in functions.entries) {
      if (!classes.containsKey(entry.key)) {
        final fn = entry.value;
        final syntheticMethod = fn.withName('build');
        classes[entry.key] = IrClass(
          name: entry.key,
          superclass: null,
          interfaces: const [],
          mixins: const [],
          isAbstract: false,
          file: fn.file,
          line: fn.line,
          fields: const {},
          methods: [syntheticMethod],
          isSyntheticFunction: true,
        );
      }
    }

    final getters = <String, String>{};
    for (final entry in functions.entries) {
      final ret = entry.value.returnType;
      if (nonEmpty(ret) != null &&
          classes.containsKey(baseType(ret)) &&
          entry.value.ops.length <= 3) {
        getters[entry.key] = baseType(ret);
      }
    }

    return SymbolIndex._(
      files: files,
      classes: classes,
      functions: functions,
      vars: vars,
      refs: refs,
      subtypes: subtypes,
      stateToWidget: stateToWidget,
      widgets: widgets,
      widgetOps: widgetOps,
      helperFunctions: helperFunctions,
      composition: composition,
      getters: getters,
      providerTypes: <String, String>{},
    );
  }

  /// Strips generic type arguments and trailing nullable `?` from a type name.
  static String baseType(String? typeName) {
    if (typeName == null || typeName.isEmpty) return '';
    final stripped = typeName.replaceAll(_genericTailPattern, '').trim();
    return stripped.endsWith('?')
        ? stripped.substring(0, stripped.length - 1)
        : stripped;
  }

  /// Maps a `State<W>` class name to its owning widget `W`, or returns [name].
  String ownerWidget(String name) => stateToWidget[name] ?? name;

  /// Resolves an abstract class to its first concrete subclass, if any.
  String resolveImpl(String typeName) {
    final base = baseType(typeName);
    final cls = classes[base];
    if (cls != null && cls.isAbstract) {
      for (final sub in subtypes[base] ?? const <String>[]) {
        final subCls = classes[sub];
        if (subCls != null && !subCls.isAbstract) {
          return sub;
        }
      }
    }
    return base;
  }

  /// Returns whether [className] is [ancestor] or inherits from it.
  bool isSubtypeOf(String className, String ancestor, [int depth = 0]) {
    if (className == ancestor) return true;
    if (depth > 5) return false;
    final cls = classes[className];
    if (cls == null) return false;
    final sup = baseType(cls.superclass);
    if (sup.isNotEmpty && isSubtypeOf(sup, ancestor, depth + 1)) return true;
    for (final iface in cls.interfaces) {
      if (isSubtypeOf(baseType(iface), ancestor, depth + 1)) return true;
    }
    return false;
  }

  /// Best-effort type inference for a call target expression within [clsName]
  /// and optional [method].
  String? inferType(String clsName, IrMethod? method, String? expr) {
    var e = (expr ?? '').replaceAll('this.', '').replaceAll('widget.', '');
    while (e.endsWith('!') || e.endsWith('?')) {
      e = e.substring(0, e.length - 1);
    }

    final genericMatch = _diLookupPattern.firstMatch(e);
    if (genericMatch != null) return genericMatch.group(1);

    final refMatch = _refLookupPattern.firstMatch(e);
    if (refMatch != null) {
      final provType = providerTypes[refMatch.group(1)!];
      if (provType != null) return baseType(provType);
    }

    final fields = classes[clsName]?.fields;
    if (fields != null && fields.containsKey(e)) {
      return resolveImpl(fields[e]!);
    }

    if (getters.containsKey(e)) {
      return getters[e];
    }

    if (method != null) {
      for (final op in method.ops) {
        final src = op.source ?? '';
        if (op.name == '#var' &&
            op.stringLiteral == e &&
            src.trimRight() != e &&
            src.length < 160) {
          final stripped = src.replaceFirst(_leadingAwaitPattern, '');
          return inferType(clsName, null, stripped);
        }
      }
    }

    return null;
  }

  /// Resolves a variable or `ClassName.varName` to its string literal value.
  String? varString(String name, [String? className]) {
    final direct = vars[name];
    if (direct != null) return direct.stringLiteral;
    if (className != null) {
      return vars['$className.$name']?.stringLiteral;
    }
    return null;
  }

  /// Iterates over every operation in every class (including synthetic
  /// top-level function wrappers).
  Iterable<ClassMethodOp> get allOps sync* {
    for (final cls in classes.values) {
      for (final method in cls.methods) {
        for (final op in method.ops) {
          yield ClassMethodOp(cls: cls, method: method, op: op);
        }
      }
    }
  }

  /// Number of real (non-synthetic) classes in the IR.
  int get realClassCount => classes.entries
      .where((e) => !e.key.startsWith('var:') && !functions.containsKey(e.key))
      .length;

  /// All top-level getters/functions whose return type looks like a generated
  /// localizations class (e.g. `AppLocalizations`).
  Set<String> findLocalizationsAccessors() {
    final accessors = <String>{'l10n'};
    for (final entry in functions.entries) {
      final ret = baseType(entry.value.returnType);
      if (ret.endsWith('Localizations') || ret == 'S') {
        accessors.add(entry.key);
      }
    }
    return accessors;
  }

  /// All top-level variable names initialized with `GoRouter(...)`.
  Set<String> findGoRouterVars() {
    final names = <String>{};
    for (final entry in vars.entries) {
      if ((entry.value.source ?? '').startsWith('GoRouter(')) {
        names.add(entry.key);
      }
    }
    return names;
  }

  /// Non-widget classes whose body directly checks `kIsWeb`, `Platform.is*`,
  /// or `TargetPlatform.*` and exposes static `is*` platform helper getters.
  Set<String> findPlatformHelperClasses() {
    final candidates = <String>{};
    for (final r in refs) {
      final cls = r.enclosingClass;
      if (cls == null ||
          widgets.contains(cls) ||
          stateToWidget.containsKey(cls)) {
        continue;
      }
      if (_corePlatformRefPattern.hasMatch(r.ref)) {
        candidates.add(cls);
      }
    }
    return candidates;
  }

  static const Set<String> _widgetBases = {
    'StatelessWidget',
    'StatefulWidget',
    'ConsumerWidget',
    'ConsumerStatefulWidget',
    'HookWidget',
    'HookConsumerWidget',
    'StatefulHookWidget',
    'StatefulHookConsumerWidget',
    'GetView',
    'GetWidget',
  };

  static final RegExp _stateSuperPattern = RegExp(
    r'^(?:Consumer)?State<(\w+)>',
  );
  static final RegExp _widgetSuffixPattern = RegExp(
    r'(StatelessWidget|StatefulWidget|GetItWidget)$',
  );
  static final RegExp _genericTailPattern = RegExp(r'<.*');
  static final RegExp _diLookupPattern = RegExp(
    r'(?:read|watch|sl|get|of)<(\w+)>\(',
  );
  static final RegExp _refLookupPattern = RegExp(r'ref\.(?:read|watch)\((\w+)');
  static final RegExp _leadingAwaitPattern = RegExp(r'^await ');
  static final RegExp _corePlatformRefPattern = RegExp(
    r'^(?:kIsWeb|Platform\.is\w+|TargetPlatform\.\w+)$',
  );
}
