/// Typed records for the declarations of a scanned project.
library;

import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/source/line_info.dart';

/// One parsed Dart file of the project.
class SourceUnit {
  /// Creates a record for the parsed file at [path].
  SourceUnit(this.path, this.unit, this.lineInfo)
    : imports = [
        for (final d in unit.directives)
          if (d is ImportDirective) d.uri.stringValue ?? '',
      ],
      prefixes = {
        for (final d in unit.directives)
          if (d is ImportDirective && d.prefix != null) d.prefix!.name,
      };

  /// Project-relative POSIX path.
  final String path;

  /// Parsed syntax tree.
  final CompilationUnit unit;

  /// Offset to line mapping.
  final LineInfo lineInfo;

  /// Import URIs.
  final List<String> imports;

  /// Import prefixes (`import '..' as http`).
  final Set<String> prefixes;

  /// 1-based line of [node].
  int lineOf(AstNode node) => lineInfo.getLocation(node.offset).lineNumber;

  /// Whether any import starts with `package:[name]/`.
  bool importsPackage(String name) =>
      imports.any((uri) => uri.startsWith('package:$name/'));
}

/// A declared type reference: a name and its type arguments.
class TypeRef {
  /// Creates a reference to [name].
  const TypeRef(this.name, [this.args = const []]);

  /// Simple type name, without import prefix.
  final String name;

  /// Type arguments. For a function type, the single entry is the return type.
  final List<TypeRef> args;

  /// Reads a type annotation, or `null` when there is none.
  static TypeRef? of(TypeAnnotation? annotation) {
    if (annotation is NamedType) {
      return TypeRef(annotation.name.lexeme, [
        for (final a
            in annotation.typeArguments?.arguments ?? <TypeAnnotation>[])
          of(a) ?? const TypeRef('dynamic'),
      ]);
    }
    if (annotation is GenericFunctionType) {
      final result = of(annotation.returnType);
      return TypeRef('Function', [?result]);
    }
    return null;
  }

  /// The awaited type: `T` for `Future<T>`, otherwise this type.
  TypeRef get awaited =>
      (name == 'Future' || name == 'FutureOr') && args.isNotEmpty
      ? args.first
      : this;

  @override
  String toString() => args.isEmpty ? name : '$name<${args.join(', ')}>';
}

/// A field, static constant or top-level variable.
class VariableInfo {
  /// Creates a record for one declared variable.
  VariableInfo({
    required this.name,
    required this.type,
    required this.initializer,
    required this.node,
    required this.unit,
    this.owner,
    this.isStatic = false,
  });

  final String name;
  final TypeRef? type;
  final Expression? initializer;

  /// The declaring node.
  final AstNode node;
  final SourceUnit unit;
  final ClassInfo? owner;
  final bool isStatic;
}

/// A method, getter, constructor or top-level function.
class FunctionInfo {
  /// Creates a record for one function-like declaration.
  FunctionInfo({
    required this.name,
    required this.node,
    required this.unit,
    required this.parameters,
    required this.body,
    required this.returnType,
    this.owner,
    this.extensionOn,
    this.isStatic = false,
    this.isGetter = false,
    this.metadata = const [],
  });

  final String name;

  /// The declaring syntax node.
  final AstNode node;
  final SourceUnit unit;
  final FormalParameterList? parameters;
  final FunctionBody? body;
  final TypeRef? returnType;
  final ClassInfo? owner;

  /// The extended type, for extension members.
  final String? extensionOn;
  final bool isStatic;
  final bool isGetter;
  final List<Annotation> metadata;

  /// Whether the function has no implementation of its own.
  bool get isAbstract => body == null || body is EmptyFunctionBody;
}

/// A class, mixin or enum.
class ClassInfo {
  /// Creates an empty record that the loader fills in.
  ClassInfo({
    required this.name,
    required this.id,
    required this.node,
    required this.unit,
    required this.superclass,
    required this.mixins,
    required this.interfaces,
    required this.metadata,
    this.isAbstract = false,
    this.isEnum = false,
  });

  final String name;

  /// [name], suffixed by the file when a private name repeats across files.
  final String id;
  final AstNode node;
  final SourceUnit unit;
  final TypeRef? superclass;
  final List<TypeRef> mixins;
  final List<TypeRef> interfaces;
  final List<Annotation> metadata;
  final bool isAbstract;
  final bool isEnum;

  final Map<String, VariableInfo> fields = {};
  final Map<String, FunctionInfo> methods = {};
  final Map<String, FunctionInfo> constructors = {};
  final Map<String, EnumConstantDeclaration> constants = {};

  /// 1-based line of the declaration.
  int get line => unit.lineOf(node);

  /// Superclass, mixins and interfaces.
  Iterable<TypeRef> get directSupertypes => [
    ?superclass,
    ...mixins,
    ...interfaces,
  ];

  /// The annotation called [annotation], if present.
  Annotation? annotation(String annotation) {
    for (final a in metadata) {
      if (a.name.name == annotation) return a;
    }
    return null;
  }
}
