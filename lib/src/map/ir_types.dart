/// Typed representations of the IR produced by the `ir` stage, plus helpers
/// for disambiguating file-private Dart symbols that collide across files.
library;

export 'util.dart';

/// A single Dart source file's extracted intermediate representation.
class IrFile {
  const IrFile({
    required this.file,
    required this.lines,
    required this.hasError,
    required this.imports,
    required this.classes,
    required this.funcs,
    required this.vars,
    required this.refs,
    required this.strings,
  });

  final String file;
  final int lines;
  final bool hasError;
  final List<String> imports;
  final List<IrClass> classes;
  final List<IrMethod> funcs;
  final List<IrVar> vars;
  final List<IrRef> refs;
  final List<IrString> strings;
}

/// A class declaration in a Dart file.
class IrClass {
  const IrClass({
    required this.name,
    required this.superclass,
    required this.interfaces,
    required this.mixins,
    required this.isAbstract,
    required this.file,
    required this.line,
    required this.fields,
    required this.methods,
    this.isSyntheticFunction = false,
    this.isEnum = false,
    this.annotations = const [],
  });

  final String name;
  final String? superclass;
  final List<String> interfaces;
  final List<String> mixins;
  final bool isAbstract;
  final String file;
  final int line;
  final Map<String, String> fields;
  final List<IrMethod> methods;

  /// True when synthesized from a top-level function so uniform call-tracing
  /// and API/storage scanning work across both classes and top-level functions.
  final bool isSyntheticFunction;

  /// True when this declaration is an `enum`.
  final bool isEnum;

  /// Annotation names attached to the class declaration (e.g. `freezed`).
  final List<String> annotations;

  Map<String, IrMethod> get methodMap => {
        for (final method in methods) method.name: method,
      };
}

/// A method or top-level function in a Dart file.
class IrMethod {
  const IrMethod({
    required this.name,
    required this.line,
    required this.file,
    required this.returnType,
    required this.params,
    required this.ops,
  });

  final String name;
  final int line;
  final String file;
  final String? returnType;
  final String? params;
  final List<IrOp> ops;

  IrMethod withName(String newName) => IrMethod(
        name: newName,
        line: line,
        file: file,
        returnType: returnType,
        params: params,
        ops: ops,
      );
}

/// A single operation (call, variable binding, throw, emit, etc.) in a method.
class IrOp {
  const IrOp({
    required this.name,
    required this.line,
    required this.target,
    required this.stringLiteral,
    required this.source,
    required this.typeArgs,
    required this.positionalArgs,
    required this.namedArgs,
    required this.namedStrings,
    required this.callbackOn,
    required this.condition,
    required this.switchCase,
    required this.enclosingWidgets,
  });

  final String name;
  final int line;
  final String? target;
  final String? stringLiteral;
  final String? source;
  final String? typeArgs;
  final List<String> positionalArgs;
  final Map<String, String> namedArgs;
  final Map<String, String> namedStrings;
  final String? callbackOn;
  final String? condition;
  final String? switchCase;
  final List<String> enclosingWidgets;
}

/// A top-level or static variable/constant in a Dart file.
class IrVar {
  const IrVar({
    required this.name,
    required this.file,
    required this.line,
    required this.stringLiteral,
    required this.source,
  });

  final String name;
  final String file;
  final int line;
  final String? stringLiteral;
  final String? source;
}

/// A qualified identifier reference (e.g. `Platform.isIOS`, `kIsWeb`).
class IrRef {
  const IrRef({
    required this.ref,
    required this.line,
    required this.file,
    required this.enclosingClass,
    required this.enclosingMethod,
  });

  final String ref;
  final int line;
  final String file;
  final String? enclosingClass;
  final String? enclosingMethod;
}

/// A string literal extracted from a Dart file with its call-site context.
class IrString {
  const IrString({
    required this.value,
    required this.line,
    required this.enclosingClass,
    required this.call,
    required this.arg,
    required this.bind,
  });

  final String value;
  final int line;
  final String? enclosingClass;
  final String? call;
  final String? arg;
  final String? bind;
}

/// Parses raw IR JSON maps into typed [IrFile] objects after disambiguating
/// file-private symbols (`_foo`) that appear in more than one file.
List<IrFile> parseIrFiles(List<Map<String, Object?>> rawIr) {
  final disambiguated = _disambiguatePrivateNames(rawIr);
  return disambiguated.map(_parseFile).toList();
}

final RegExp _privateIdentPattern = RegExp(r'(?<![\w$])_\w+');
final RegExp _nonWordPattern = RegExp(r'\W');

List<Map<String, Object?>> _disambiguatePrivateNames(
  List<Map<String, Object?>> rawIr,
) {
  final filesByPrivateName = <String, Set<String>>{};
  for (final file in rawIr) {
    final filePath = _asString(file['f']) ?? '';
    for (final section in const ['classes', 'funcs', 'vars']) {
      for (final entry in _asMapList(file[section])) {
        final name = _asString(entry['n']) ?? '';
        if (name.startsWith('_')) {
          filesByPrivateName.putIfAbsent(name, () => <String>{}).add(filePath);
        }
      }
    }
  }

  final duplicated = <String>{
    for (final entry in filesByPrivateName.entries)
      if (entry.value.length > 1) entry.key,
  };

  if (duplicated.isEmpty) {
    return rawIr;
  }

  return rawIr.map((file) {
    final mine = <String>{};
    for (final section in const ['classes', 'funcs', 'vars']) {
      for (final entry in _asMapList(file[section])) {
        final name = _asString(entry['n']) ?? '';
        if (duplicated.contains(name)) {
          mine.add(name);
        }
      }
    }
    if (mine.isEmpty) {
      return file;
    }
    final filePath = _asString(file['f']) ?? '';
    final stem = filePath.endsWith('.dart')
        ? filePath.substring(0, filePath.length - 5)
        : filePath;
    final suffix = '__${stem.replaceAll(_nonWordPattern, '_')}';
    return _rewriteValue(file, mine, suffix) as Map<String, Object?>;
  }).toList();
}

Object? _rewriteValue(Object? value, Set<String> mine, String suffix) {
  if (value is String) {
    return value.replaceAllMapped(_privateIdentPattern, (match) {
      final token = match.group(0)!;
      return mine.contains(token) ? '$token$suffix' : token;
    });
  }
  if (value is List<Object?>) {
    return [for (final item in value) _rewriteValue(item, mine, suffix)];
  }
  if (value is Map<Object?, Object?>) {
    return <String, Object?>{
      for (final entry in value.entries)
        entry.key.toString(): (entry.key == 'f' || entry.key == 'imports')
            ? entry.value
            : _rewriteValue(entry.value, mine, suffix),
    };
  }
  return value;
}

IrFile _parseFile(Map<String, Object?> raw) {
  final filePath = _asString(raw['f']) ?? '';
  return IrFile(
    file: filePath,
    lines: _asInt(raw['lines']),
    hasError: _asBool(raw['err']),
    imports: _asStringList(raw['imports']),
    classes: _asMapList(raw['classes']).map((c) => _parseClass(c, filePath)).toList(),
    funcs: _asMapList(raw['funcs']).map((m) => _parseMethod(m, filePath)).toList(),
    vars: _asMapList(raw['vars']).map((v) => _parseVar(v, filePath)).toList(),
    refs: _asMapList(raw['refs']).map((r) => _parseRef(r, filePath)).toList(),
    strings: _asMapList(raw['strs']).map(_parseString).toList(),
  );
}

IrClass _parseClass(Map<String, Object?> raw, String defaultFile) {
  final filePath = _asString(raw['f']) ?? defaultFile;
  return IrClass(
    name: _asString(raw['n']) ?? '',
    superclass: _asString(raw['x']),
    interfaces: _asStringList(raw['i']),
    mixins: _asStringList(raw['w']),
    isAbstract: _asBool(raw['abs']),
    file: filePath,
    line: _asInt(raw['l']),
    fields: _asStringMap(raw['fields']),
    methods: _asMapList(raw['m']).map((m) => _parseMethod(m, filePath)).toList(),
    isEnum: _asBool(raw['enum']),
    annotations: _asStringList(raw['ann']),
  );
}

IrMethod _parseMethod(Map<String, Object?> raw, String filePath) {
  return IrMethod(
    name: _asString(raw['n']) ?? '',
    line: _asInt(raw['l']),
    file: _asString(raw['f']) ?? filePath,
    returnType: _asString(raw['ret']),
    params: _asString(raw['p']),
    ops: _asMapList(raw['ops']).map(_parseOp).toList(),
  );
}

IrOp _parseOp(Map<String, Object?> raw) {
  return IrOp(
    name: _asString(raw['n']) ?? '',
    line: _asInt(raw['l']),
    target: _asString(raw['t']),
    stringLiteral: _asString(raw['s']),
    source: _asString(raw['src']),
    typeArgs: _asString(raw['ta']),
    positionalArgs: _asStringList(raw['pa']),
    namedArgs: _asStringMap(raw['na']),
    namedStrings: _asStringMap(raw['ns']),
    callbackOn: _asString(raw['on']),
    condition: _asString(raw['if']),
    switchCase: _asString(raw['case']),
    enclosingWidgets: _asStringList(raw['in']),
  );
}

IrVar _parseVar(Map<String, Object?> raw, String defaultFile) {
  return IrVar(
    name: _asString(raw['n']) ?? '',
    file: _asString(raw['f']) ?? defaultFile,
    line: _asInt(raw['l']),
    stringLiteral: _asString(raw['s']),
    source: _asString(raw['src']),
  );
}

IrRef _parseRef(Map<String, Object?> raw, String filePath) {
  return IrRef(
    ref: _asString(raw['r']) ?? '',
    line: _asInt(raw['l']),
    file: filePath,
    enclosingClass: _asString(raw['c']),
    enclosingMethod: _asString(raw['m']),
  );
}

IrString _parseString(Map<String, Object?> raw) {
  return IrString(
    value: _asString(raw['s']) ?? '',
    line: _asInt(raw['l']),
    enclosingClass: _asString(raw['c']),
    call: _asString(raw['call']),
    arg: _asString(raw['arg']),
    bind: _asString(raw['bind']),
  );
}

String? _asString(Object? value) => value is String ? value : null;

int _asInt(Object? value) => value is int ? value : 0;

bool _asBool(Object? value) {
  if (value is bool) return value;
  if (value is int) return value != 0;
  return false;
}

List<Map<String, Object?>> _asMapList(Object? value) {
  if (value is! List<Object?>) return const [];
  final result = <Map<String, Object?>>[];
  for (final item in value) {
    if (item is Map<Object?, Object?>) {
      result.add({
        for (final e in item.entries) e.key.toString(): e.value,
      });
    }
  }
  return result;
}

List<String> _asStringList(Object? value) {
  if (value is! List<Object?>) return const [];
  return [
    for (final item in value)
      if (item is String) item,
  ];
}

Map<String, String> _asStringMap(Object? value) {
  if (value is! Map<Object?, Object?>) return const {};
  final result = <String, String>{};
  for (final entry in value.entries) {
    if (entry.value is String) {
      result[entry.key.toString()] = entry.value! as String;
    }
  }
  return result;
}
