/// Typed intermediate representation models produced by the syntax-only IR extractor.
library;

/// Extracted syntax-level IR for a single Dart source file.
class FileIr {
  /// Creates a [FileIr] record for [file].
  FileIr({
    required this.file,
    required this.lines,
    required this.errorCount,
    required this.imports,
    required this.classes,
    required this.vars,
    required this.refs,
    required this.funcs,
    required this.strs,
    this.readError,
  });

  /// Project-relative POSIX path of the Dart file (e.g. `lib/main.dart`).
  final String file;

  /// Total line count of the file, or `0` if the file could not be read.
  final int lines;

  /// Number of syntax diagnostics reported by the parser, or `1` on read error.
  final int errorCount;

  /// Non-null error message when the file could not be read from disk.
  final String? readError;

  /// URI strings from `import` and `export` directives.
  final List<String?> imports;

  /// Classes and enums declared in this file.
  final List<ClassIr> classes;

  /// Static const/literal class fields and top-level variable declarations.
  final List<VarIr> vars;

  /// Prefixed identifiers, property accesses, and platform flag references.
  final List<RefIr> refs;

  /// Top-level functions and top-level variable initializer bodies.
  final List<FunctionIr> funcs;

  /// String literals with their surrounding usage slot metadata.
  final List<StringLiteralIr> strs;

  /// Serializes this file IR into the JSON map structure expected by downstream stages.
  Map<String, Object?> toJson() {
    final map = <String, Object?>{
      'strs': strs.map((s) => s.toJson()).toList(),
      'f': file,
      'lines': lines,
      'err': errorCount,
      'imports': imports,
      'classes': classes.map((c) => c.toJson()).toList(),
      'vars': vars.map((v) => v.toJson()).toList(),
      'refs': refs.map((r) => r.toJson()).toList(),
      'funcs': funcs.map((fn) => fn.toJson(includeFile: true)).toList(),
    };
    if (readError != null) {
      map['readError'] = readError;
    }
    return map;
  }
}

/// Extracted metadata for a class or enum declaration.
class ClassIr {
  /// Creates a [ClassIr] record.
  ClassIr({
    required this.name,
    required this.extendsType,
    required this.implementsTypes,
    required this.withTypes,
    required this.isAbstract,
    required this.annotations,
    required this.file,
    required this.line,
    required this.fields,
    required this.methods,
    this.isEnum = false,
  });

  /// Declared type name.
  final String name;

  /// Superclass source text from `extends`, if any.
  final String? extendsType;

  /// Implemented interface source texts.
  final List<String> implementsTypes;

  /// Mixed-in type source texts.
  final List<String> withTypes;

  /// Whether this declaration is `abstract` or `sealed`.
  final bool isAbstract;

  /// Annotation names attached to the declaration.
  final List<String> annotations;

  /// Project-relative file path.
  final String file;

  /// 1-based start line of the declaration.
  final int line;

  /// Map of field name to type (or truncated initializer/dynamic).
  final Map<String, String> fields;

  /// Methods and constructors declared inside this type.
  final List<FunctionIr> methods;

  /// Whether this declaration is an `enum`.
  final bool isEnum;

  /// Serializes this class/enum IR into a JSON-compatible map.
  Map<String, Object?> toJson() {
    final map = <String, Object?>{
      'n': name,
      'x': extendsType,
      'i': implementsTypes,
      'w': withTypes,
    };
    if (isEnum) {
      map['enum'] = true;
    }
    map['abs'] = isAbstract;
    map['an'] = annotations;
    map['f'] = file;
    map['l'] = line;
    map['fields'] = fields;
    map['m'] = methods.map((m) => m.toJson(includeFile: false)).toList();
    return map;
  }
}

/// Extracted metadata for a method, constructor, top-level function, or var initializer body.
class FunctionIr {
  /// Creates a [FunctionIr] record.
  FunctionIr({
    required this.name,
    required this.line,
    required this.endLine,
    required this.returnType,
    required this.params,
    required this.file,
    required this.ops,
  });

  /// Function/method name, `new`/`new.named`, or `var:<name>`.
  final String name;

  /// 1-based start line.
  final int line;

  /// 1-based end line.
  final int endLine;

  /// Return type source text, if present.
  final String? returnType;

  /// Truncated parameter list source text, if applicable.
  final String? params;

  /// Project-relative file path (emitted only for top-level functions).
  final String file;

  /// Operations observed inside this body.
  final List<OpIr> ops;

  /// Serializes this function IR into a JSON-compatible map.
  Map<String, Object?> toJson({required bool includeFile}) {
    final map = <String, Object?>{
      'n': name,
      'l': line,
      'e': endLine,
      'ret': returnType,
      'p': params,
      'ops': ops.map((op) => op.toJson()).toList(),
    };
    if (includeFile) {
      map['f'] = file;
    }
    return map;
  }
}

/// Extracted operation (call, constructor invocation, variable, throw, catch, etc.).
class OpIr {
  /// Creates an [OpIr] record.
  OpIr({
    required this.name,
    required this.target,
    required this.line,
    this.typeArguments,
    this.isNew = false,
    this.hasStringSlot = false,
    this.stringValue,
    this.positionalArgs,
    this.namedArgs,
    this.namedStrings,
    this.source,
    this.callbackContext,
    this.enclosingCalls,
    this.ifCondition,
    this.switchCase,
  });

  /// Operation name or synthetic `#` tag (`#var`, `#throw`, `#catch`, `#is`, `#ret`, `#set`, `#status`).
  final String name;

  /// Target expression source text, if any.
  final String? target;

  /// 1-based source line of the operation.
  int line;

  /// Type arguments source text, if present.
  final String? typeArguments;

  /// Whether this op represents an explicit instance creation expression.
  final bool isNew;

  /// Whether the `'s'` key should be emitted in JSON.
  final bool hasStringSlot;

  /// Extracted string literal or synthetic detail value.
  final String? stringValue;

  /// Truncated positional argument expressions.
  final List<String>? positionalArgs;

  /// Map of named argument names to truncated expressions.
  final Map<String, String>? namedArgs;

  /// Map of named argument names to extracted string literals.
  final Map<String, String>? namedStrings;

  /// Truncated initializer expression source (for `#var`).
  final String? source;

  /// Enclosing callback slot name (e.g. `MaterialPageRoute.builder`).
  String? callbackContext;

  /// Up to 6 enclosing call names.
  List<String>? enclosingCalls;

  /// Enclosing `if` condition expression, if inside a `then` branch.
  String? ifCondition;

  /// Enclosing `switch` case expression or guarded pattern, if any.
  String? switchCase;

  /// Serializes this operation into a JSON-compatible map.
  Map<String, Object?> toJson() {
    final map = <String, Object?>{
      'n': name,
      't': target,
    };
    if (typeArguments != null) map['ta'] = typeArguments;
    if (isNew) map['new'] = true;
    if (hasStringSlot) map['s'] = stringValue;
    if (positionalArgs != null) map['pa'] = positionalArgs;
    if (namedArgs != null) map['na'] = namedArgs;
    if (namedStrings != null) map['ns'] = namedStrings;
    if (source != null) map['src'] = source;
    map['l'] = line;
    if (callbackContext != null) map['on'] = callbackContext;
    if (enclosingCalls != null) map['in'] = enclosingCalls;
    if (ifCondition != null) map['if'] = ifCondition;
    if (switchCase != null) map['case'] = switchCase;
    return map;
  }
}

/// Extracted variable or static field declaration.
class VarIr {
  /// Creates a [VarIr] record.
  VarIr({
    required this.name,
    required this.stringValue,
    required this.file,
    required this.line,
    this.includeSourceAndType = false,
    this.source,
    this.typeName,
  });

  /// Variable name (or `ClassName.fieldName` for static fields).
  final String name;

  /// Extracted string literal initializer, if any.
  final String? stringValue;

  /// Whether `'src'` and `'t'` keys should be included (true for top-level vars).
  final bool includeSourceAndType;

  /// Truncated initializer expression source.
  final String? source;

  /// Declared type source text, if present.
  final String? typeName;

  /// Project-relative file path.
  final String file;

  /// 1-based line of the variable declaration.
  final int line;

  /// Serializes this variable IR into a JSON-compatible map.
  Map<String, Object?> toJson() {
    final map = <String, Object?>{
      'n': name,
      's': stringValue,
    };
    if (includeSourceAndType) {
      map['src'] = source;
      map['t'] = typeName;
    }
    map['f'] = file;
    map['l'] = line;
    return map;
  }
}

/// Extracted identifier or property access reference.
class RefIr {
  /// Creates a [RefIr] record.
  RefIr({
    required this.reference,
    required this.line,
    required this.className,
    required this.methodName,
  });

  /// Reference expression source text.
  final String reference;

  /// 1-based source line.
  final int line;

  /// Enclosing class or enum name, if any.
  final String? className;

  /// Enclosing method or function name, if any.
  final String? methodName;

  /// Serializes this reference into a JSON-compatible map.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'r': reference,
      'l': line,
      'c': className,
      'm': methodName,
    };
  }
}

/// Extracted string literal with its surrounding syntactic slot.
class StringLiteralIr {
  /// Creates a [StringLiteralIr] record.
  StringLiteralIr({
    required this.value,
    required this.line,
    required this.arg,
    required this.call,
    required this.isReturn,
    required this.bind,
    required this.className,
    required this.methodName,
  });

  /// Extracted and truncated string literal text.
  final String value;

  /// 1-based source line.
  final int line;

  /// Named argument name or `#index` positional argument slot, if inside a call.
  final String? arg;

  /// Enclosing call target/method or constructor name, if inside a call.
  final String? call;

  /// Whether the string is part of a `return` or `=>` expression.
  final bool isReturn;

  /// Bound variable or assignment target name, if any.
  final String bind;

  /// Enclosing class or enum name, if any.
  final String? className;

  /// Enclosing method or function name, if any.
  final String? methodName;

  /// Serializes this string literal IR into a JSON-compatible map.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      's': value,
      'l': line,
      'arg': arg,
      'call': call,
      'ret': isReturn,
      'bind': bind,
      'c': className,
      'm': methodName,
    };
  }
}
