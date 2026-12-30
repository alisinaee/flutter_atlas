/// The project-wide type table, built from syntax only.
library;

import 'package:analyzer/dart/analysis/features.dart';
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:path/path.dart' as p;

import '../ir/ast_helpers.dart';
import '../scan/parsed_sources.dart';
import 'declarations.dart';
import 'known_types.dart';

export 'declarations.dart';

final RegExp _nonWord = RegExp(r'\W');
final RegExp _protobuf = RegExp(r'\.pb(\w*)?\.dart$');

/// Every declaration of a project, with lookups across files.
class Project {
  Project._(this.units);

  /// Parses all non-generated Dart files under `<root>/lib`, or takes them from
  /// [sources] of the same project.
  factory Project.load(String root, {ParsedSources? sources}) {
    final parsed = sources ?? ParsedSources.load(root);
    // Unreadable files are already reported by the IR stage.
    return Project._([
      for (final file in parsed.files)
        if (file.result case final result?)
          SourceUnit(file.path, result.unit, result.lineInfo),
    ]).._index();
  }

  /// Builds the table from `path -> content` pairs.
  factory Project.fromSources(Map<String, String> sources) {
    final units = <SourceUnit>[];
    for (final entry in sources.entries) {
      final result = parseString(
        content: entry.value,
        throwIfDiagnostics: false,
        featureSet: FeatureSet.latestLanguageVersion(),
      );
      units.add(SourceUnit(entry.key, result.unit, result.lineInfo));
    }
    return Project._(units).._index();
  }

  final List<SourceUnit> units;
  final Map<String, List<ClassInfo>> classes = {};
  final Map<String, List<FunctionInfo>> functions = {};
  final Map<String, List<VariableInfo>> variables = {};
  final Map<String, List<FunctionInfo>> extensionMembers = {};
  final Map<String, TypeRef> typedefs = {};
  final Map<CompilationUnit, SourceUnit> _byUnit = {};
  final Map<AstNode, ClassInfo> _classByNode = {};
  final Map<AstNode, FunctionInfo> _functionByNode = {};
  final Set<String> _repeatedPrivate = {};
  final Map<String, Set<String>> _superCache = {};
  Map<String, List<ClassInfo>>? _subtypes;

  /// Every class, mixin and enum.
  Iterable<ClassInfo> get allClasses => classes.values.expand((c) => c);

  /// The file [node] belongs to.
  SourceUnit unitOf(AstNode node) =>
      _byUnit[node.thisOrAncestorOfType<CompilationUnit>()!]!;

  /// Line of [node] in its file.
  int lineOf(AstNode node) => unitOf(node).lineOf(node);

  Set<SourceUnit>? _reachable;

  /// Files that some `main` imports, directly or not. Development scripts that
  /// nothing ships are left out. Without a `lib/main*.dart` every file counts.
  Set<SourceUnit> reachableFromMain() => _reachable ??= () {
    final byPath = {for (final u in units) u.path: u};
    final queue = [
      for (final u in units)
        if (RegExp(r'^lib/main\w*\.dart$').hasMatch(u.path)) u,
    ];
    if (queue.isEmpty) return units.toSet();
    final seen = <SourceUnit>{};
    while (queue.isNotEmpty) {
      final unit = queue.removeLast();
      if (!seen.add(unit)) continue;
      for (final d in unit.unit.directives) {
        if (d is! UriBasedDirective) continue;
        final uris = [
          d.uri.stringValue,
          if (d is NamespaceDirective)
            for (final c in d.configurations) c.uri.stringValue,
        ];
        for (final uri in uris) {
          final next = byPath[_importedPath(unit, uri ?? '')];
          if (next != null) queue.add(next);
        }
      }
    }
    return seen;
  }();

  /// Whether [name], written in [unit], means the class or function of one of
  /// [packages]: the file imports the package, and neither it nor a project
  /// file it imports directly declares that name.
  bool fromPackage(String name, SourceUnit unit, List<String> packages) {
    if (!packages.any(unit.importsPackage)) return false;
    final declared = [
      for (final cls in classes[name] ?? const <ClassInfo>[]) cls.unit,
      for (final function in functions[name] ?? const <FunctionInfo>[])
        function.unit,
    ];
    if (declared.isEmpty) return true;
    final visible = {
      unit.path,
      for (final uri in unit.imports) _importedPath(unit, uri),
    };
    return !declared.any((other) => visible.contains(other.path));
  }

  /// The project file [uri] names, seen from [from]. A `package:` URI is
  /// matched by its path, so the project's own package name is not needed.
  String _importedPath(SourceUnit from, String uri) {
    if (uri.startsWith('package:')) {
      final slash = uri.indexOf('/');
      return slash < 0 ? '' : 'lib${uri.substring(slash)}';
    }
    if (uri.startsWith('dart:')) return '';
    return p.posix.normalize(p.posix.join(p.posix.dirname(from.path), uri));
  }

  /// The class that lexically contains [node].
  ClassInfo? enclosingClass(AstNode node) {
    for (AstNode? n = node; n != null; n = n.parent) {
      final found = _classByNode[n];
      if (found != null) return found;
    }
    return null;
  }

  /// The method, constructor or top-level function that contains [node].
  FunctionInfo? enclosingFunction(AstNode node) {
    for (AstNode? n = node; n != null; n = n.parent) {
      final found = _functionByNode[n];
      if (found != null) return found;
    }
    return null;
  }

  /// The record of the function declared by [node].
  FunctionInfo? functionAt(AstNode node) => _functionByNode[node];

  /// The record of the class declared by [node].
  ClassInfo? classAt(AstNode node) => _classByNode[node];

  /// The class called [name], preferring one declared in [from].
  ClassInfo? classNamed(String? name, [SourceUnit? from]) =>
      _pick(classes[name], (c) => c.unit, from);

  /// The top-level function called [name].
  FunctionInfo? functionNamed(String name, [SourceUnit? from]) =>
      _pick(functions[name], (f) => f.unit, from);

  /// The top-level variable called [name].
  VariableInfo? variableNamed(String name, [SourceUnit? from]) =>
      _pick(variables[name], (v) => v.unit, from);

  T? _pick<T>(List<T>? all, SourceUnit Function(T) unitOf, SourceUnit? from) {
    if (all == null || all.isEmpty) return null;
    if (from != null) {
      for (final item in all) {
        if (identical(unitOf(item), from)) return item;
      }
    }
    return all.first;
  }

  /// Map-stage id of a declaration called [name] in [unit].
  String idOf(String name, SourceUnit unit) {
    if (!_repeatedPrivate.contains(name)) return name;
    final stem = unit.path.substring(0, unit.path.length - 5);
    return '${name}__${stem.replaceAll(_nonWord, '_')}';
  }

  /// Whether [unit] was written by a code generator rather than by hand.
  bool isGenerated(SourceUnit unit) =>
      unit.path.startsWith('lib/generated/') || _protobuf.hasMatch(unit.path);

  /// Every supertype name of [name], transitively, including [name] itself.
  Set<String> supertypes(String name) {
    final cached = _superCache[name];
    if (cached != null) return cached;
    final seen = <String>{};
    final queue = <String>[name];
    while (queue.isNotEmpty) {
      final current = queue.removeLast();
      if (!seen.add(current)) continue;
      final cls = classNamed(current);
      if (cls != null) {
        queue.addAll(cls.directSupertypes.map((t) => t.name));
      }
      final alias = typedefs[current];
      if (alias != null) queue.add(alias.name);
      queue.addAll(packageSupertypes[current] ?? const []);
    }
    return _superCache[name] = seen;
  }

  /// Whether [name] is [ancestor] or inherits from it.
  bool isA(String? name, String ancestor) =>
      name != null && supertypes(name).contains(ancestor);

  /// Whether [cls] is a widget.
  bool isWidget(ClassInfo cls) =>
      supertypes(cls.name).any(widgetBases.contains);

  /// Project classes that directly or indirectly extend [name].
  Iterable<ClassInfo> subtypesOf(String name) sync* {
    var table = _subtypes;
    if (table == null) {
      table = {};
      for (final cls in allClasses) {
        for (final sup in supertypes(cls.name)) {
          if (sup != cls.name) (table[sup] ??= []).add(cls);
        }
      }
      _subtypes = table;
    }
    yield* table[name] ?? const [];
  }

  /// The method or getter [member] of [type], looking up the hierarchy and
  /// then in extensions.
  FunctionInfo? method(String type, String member) {
    final supers = supertypes(type);
    for (final name in supers) {
      final found = classNamed(name)?.methods[member];
      if (found != null) return found;
    }
    for (final e in extensionMembers[member] ?? const <FunctionInfo>[]) {
      if (supers.contains(e.extensionOn)) return e;
    }
    return null;
  }

  /// The field [name] of [type] or of one of its supertypes.
  VariableInfo? field(String type, String name) {
    for (final sup in supertypes(type)) {
      final found = classNamed(sup)?.fields[name];
      if (found != null) return found;
    }
    return null;
  }

  void _index() {
    final privateFiles = <String, Set<String>>{};
    void seen(String name, SourceUnit unit) {
      if (name.startsWith('_')) (privateFiles[name] ??= {}).add(unit.path);
    }

    for (final unit in units) {
      _byUnit[unit.unit] = unit;
      for (final d in unit.unit.declarations) {
        if (d is ClassDeclaration) seen(d.namePart.typeName.lexeme, unit);
        if (d is EnumDeclaration) seen(d.namePart.typeName.lexeme, unit);
        if (d is FunctionDeclaration) seen(d.name.lexeme, unit);
        if (d is TopLevelVariableDeclaration) {
          for (final v in d.variables.variables) {
            seen(v.name.lexeme, unit);
          }
        }
      }
    }
    _repeatedPrivate.addAll([
      for (final e in privateFiles.entries)
        if (e.value.length > 1) e.key,
    ]);
    for (final unit in units) {
      final published = publishedClasses(unit.unit);
      for (final d in unit.unit.declarations) {
        _declaration(d, unit, published);
      }
    }
  }

  void _declaration(
    CompilationUnitMember d,
    SourceUnit unit,
    Map<String, ClassTypeAlias> published,
  ) {
    if (d is ClassDeclaration) {
      final alias = published[d.namePart.typeName.lexeme];
      final cls = _class(
        alias?.name.lexeme ?? d.namePart.typeName.lexeme,
        d,
        unit,
        superclass: TypeRef.of(d.extendsClause?.superclass),
        mixins: [
          ...?d.withClause?.mixinTypes,
          ...?alias?.withClause.mixinTypes,
        ],
        interfaces: [
          ...?d.implementsClause?.interfaces,
          ...?alias?.implementsClause?.interfaces,
        ],
        metadata: d.metadata,
        isAbstract:
            alias == null &&
            (d.abstractKeyword != null || d.sealedKeyword != null),
      );
      final part = d.namePart;
      if (part is PrimaryConstructorDeclaration) {
        _primaryConstructor(cls, part);
      }
      _members(cls, d.body.members);
    } else if (d is MixinDeclaration) {
      final on = d.onClause?.superclassConstraints;
      final cls = _class(
        d.name.lexeme,
        d,
        unit,
        mixins: on,
        interfaces: d.implementsClause?.interfaces,
        metadata: d.metadata,
        isAbstract: true,
      );
      _members(cls, d.body.members);
    } else if (d is EnumDeclaration) {
      final cls = _class(
        d.namePart.typeName.lexeme,
        d,
        unit,
        mixins: d.withClause?.mixinTypes,
        interfaces: d.implementsClause?.interfaces,
        metadata: d.metadata,
        isEnum: true,
      );
      for (final c in d.body.constants) {
        cls.constants[c.name.lexeme] = c;
      }
      _members(cls, d.body.members);
    } else if (d is ExtensionDeclaration) {
      final on = TypeRef.of(d.onClause?.extendedType)?.name;
      final name = d.name?.lexeme ?? 'extension on $on';
      final cls = _class(name, d, unit, metadata: d.metadata);
      _members(cls, d.body.members, extensionOn: on);
    } else if (d is FunctionDeclaration) {
      final info = FunctionInfo(
        name: d.name.lexeme,
        node: d,
        unit: unit,
        parameters: d.functionExpression.parameters,
        body: d.functionExpression.body,
        returnType: TypeRef.of(d.returnType),
        isGetter: d.isGetter,
        metadata: d.metadata,
      );
      _functionByNode[d] = info;
      (functions[info.name] ??= []).add(info);
    } else if (d is TopLevelVariableDeclaration) {
      for (final v in d.variables.variables) {
        (variables[v.name.lexeme] ??= []).add(
          VariableInfo(
            name: v.name.lexeme,
            type: TypeRef.of(d.variables.type),
            initializer: v.initializer,
            node: v,
            unit: unit,
          ),
        );
      }
    } else if (d is ClassTypeAlias) {
      if (published[d.superclass.name.lexeme] != d) {
        _class(
          d.name.lexeme,
          d,
          unit,
          superclass: TypeRef.of(d.superclass),
          mixins: d.withClause.mixinTypes,
          interfaces: d.implementsClause?.interfaces,
          metadata: d.metadata,
          isAbstract: d.abstractKeyword != null || d.sealedKeyword != null,
        );
      }
    } else if (d is GenericTypeAlias) {
      final type = TypeRef.of(d.type);
      if (type != null) typedefs[d.name.lexeme] = type;
    }
  }

  ClassInfo _class(
    String name,
    AstNode node,
    SourceUnit unit, {
    required List<Annotation> metadata,
    TypeRef? superclass,
    List<NamedType>? mixins,
    List<NamedType>? interfaces,
    bool isAbstract = false,
    bool isEnum = false,
  }) {
    List<TypeRef> refs(List<NamedType>? types) => [
      for (final t in types ?? <NamedType>[]) TypeRef.of(t)!,
    ];
    final cls = ClassInfo(
      name: name,
      id: idOf(name, unit),
      node: node,
      unit: unit,
      superclass: superclass,
      mixins: refs(mixins),
      interfaces: refs(interfaces),
      metadata: metadata,
      isAbstract: isAbstract,
      isEnum: isEnum,
    );
    _classByNode[node] = cls;
    (classes[name] ??= []).add(cls);
    return cls;
  }

  void _primaryConstructor(ClassInfo cls, PrimaryConstructorDeclaration part) {
    final info = FunctionInfo(
      name: '',
      node: part,
      unit: cls.unit,
      parameters: part.formalParameters,
      body: null,
      returnType: null,
      owner: cls,
    );
    cls.constructors[''] = info;
    _functionByNode[part] = info;
    for (final parameter in part.formalParameters.parameters) {
      final name = parameter.name?.lexeme;
      if (name == null ||
          parameter.finalKeyword == null && parameter.varKeyword == null) {
        continue;
      }
      cls.fields[name] = VariableInfo(
        name: name,
        type: TypeRef.of(parameter.type),
        initializer: null,
        node: parameter,
        unit: cls.unit,
        owner: cls,
      );
    }
  }

  void _members(
    ClassInfo cls,
    List<ClassMember> members, {
    String? extensionOn,
  }) {
    for (final m in members) {
      if (m is FieldDeclaration) {
        for (final v in m.fields.variables) {
          cls.fields[v.name.lexeme] = VariableInfo(
            name: v.name.lexeme,
            type: TypeRef.of(m.fields.type),
            initializer: v.initializer,
            node: v,
            unit: cls.unit,
            owner: cls,
            isStatic: m.isStatic,
          );
        }
      } else if (m is MethodDeclaration) {
        final info = FunctionInfo(
          name: m.name.lexeme,
          node: m,
          unit: cls.unit,
          parameters: m.parameters,
          body: m.body,
          returnType: TypeRef.of(m.returnType),
          owner: cls,
          extensionOn: extensionOn,
          isStatic: m.isStatic,
          isGetter: m.isGetter,
          metadata: m.metadata,
        );
        _functionByNode[m] = info;
        if (!m.isSetter) cls.methods[info.name] = info;
        if (extensionOn != null) {
          (extensionMembers[info.name] ??= []).add(info);
        }
      } else if (m is ConstructorDeclaration) {
        final info = FunctionInfo(
          name: m.name?.lexeme ?? '',
          node: m,
          unit: cls.unit,
          parameters: m.parameters,
          body: m.body,
          returnType: null,
          owner: cls,
          metadata: m.metadata,
        );
        _functionByNode[m] = info;
        cls.constructors[info.name] = info;
      }
    }
  }
}
